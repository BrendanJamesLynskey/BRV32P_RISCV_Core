/*
 * audio.c — the FIR audio demo on the Nexys A7 (doc/audio_demo.md), the AUDIO=1 board build.
 *
 * The hardware (fpga/audio/rtl/audio_board.v on extension slot 5) turns the PDM microphone into 16-bit samples at
 * 39.0625 kHz in a 16-deep FIFO and plays the sample written back through the capped PWM on the audio jack. For every
 * sample this program puts it in the ring and runs BOTH kernels of fpga/audio/fw/audio_fir.c (plain RV32IMC and
 * Xbrvdsp), each timed with mcycle, counts any difference between their outputs, and writes one of them (or the input)
 * to the PWM. About once a second (N_REPORT samples) it sends one line over the UART (115200 baud), without
 * stopping the sample loop (one byte per pass, when the UART is free):
 *
 *   aud n=<samples> cyc/smp=<core clocks per sample> ovf=<FIFO overflow seen> plain=<cycles> dsp=<cycles>
 *       maxp=<max> maxd=<max> diff=<samples where the kernels differ> x=<min>..<max> mean=<mean>
 *       out=<fir|dsp|byp> amp=<0|1> per=<PWM periods> low/per=<x10> fw=<x10> pins=<low pulses on AUD_PWM>
 *
 * plain= and dsp= are the mean cycles of one call of each kernel (x10, so 2872 is 287.2). low/per= is the hardware's
 * mean clocks in the PWM's low phase per period (x10), fw= is what the samples written predict (1024 - duty, x10).
 *
 * At start, before the microphone is on, a PWM self-test writes +16384 and then -16384 with the gain at its reset
 * value 16 and the amp off: the duty is 512 + ((x * 16) >> 8 >> 4), so the low phase must be 448 and then 576 clocks
 * a period, at 50 MHz / 1024 periods a second. It prints one line "pwm selftest ...".
 *
 * Switches (SW15 is the display banner):
 *   SW0  output: 0 the plain kernel's result, 1 the Xbrvdsp kernel's (they should be the same bits)
 *   SW1  1: bypass, the input straight to the PWM
 *   SW2  1: amp on (AUD_SD). Off by default; the gain stays at its reset value 16 (-24 dBFS) and the hardware caps
 *        it at 64 (-12 dBFS). The amp is enabled only after the microphone is running.
 * 7-segment display (SW15 down): the selected kernel's mean cycles per call, in decimal.
 */
#include <stdint.h>
#define AUDIO_FIR_LIB
#include "audio_fir.c"

#define REG(a)   (*(volatile uint32_t *)(a))
#define GPIO_OUT REG(0x20000000u)
#define GPIO_IN  REG(0x20000004u)
#define GPIO_DIR REG(0x20000008u)
#define UART_TX     REG(0x20000100u)
#define UART_STATUS REG(0x20000108u)        /* bit 0 tx busy */
#define A_DATA   REG(0x20000500u)
#define A_STATUS REG(0x20000504u)
#define A_GAIN   REG(0x20000508u)
#define A_CTRL   REG(0x2000050Cu)
#define A_MODPER REG(0x20000510u)
#define A_MODLOW REG(0x20000514u)
#define A_PINPUL REG(0x20000518u)

#ifndef N_REPORT
#define N_REPORT 39062                      /* samples per report line: about 1 s */
#endif
#ifndef SELFTEST_CYC
#define SELFTEST_CYC (1u << 20)             /* core clocks per self-test phase (21 ms at 50 MHz) */
#endif
/* Held as data, not as immediates, so that the simulation's shorter values (sim_board.sh) change no instruction and
   no address: the simulated image has the board image's layout, and the same cache behaviour. */
static volatile uint32_t n_report = N_REPORT, selftest_cyc = SELFTEST_CYC;

static inline uint32_t rd_cycle(void) { uint32_t v; __asm__ volatile ("csrr %0, mcycle" : "=r"(v) :: "memory"); return v; }

__attribute__((noinline)) static int16_t k_plain(const int16_t *w, int p) { return fir_plain(w, p); }
__attribute__((noinline)) static int16_t k_dsp(const int16_t *w, int p)   { return fir_dsp(w, p); }

/* ---- the UART, a byte at a time from a buffer, so the sample loop never waits for it ---- */
static char tx[512];
static unsigned tx_head, tx_len;

static void pump(void)
{
  if (tx_head < tx_len && !(UART_STATUS & 1)) UART_TX = (uint8_t)tx[tx_head++];
}

static char *put_s(char *p, const char *s) { while (*s) *p++ = *s++; return p; }

static char *put_u(char *p, uint32_t v)
{
  char b[11]; int n = 0;
  do { b[n++] = (char)('0' + v % 10); v /= 10; } while (v);
  while (n) *p++ = b[--n];
  return p;
}

static char *put_i(char *p, int32_t v) { if (v < 0) { *p++ = '-'; return put_u(p, (uint32_t)(-v)); } return put_u(p, (uint32_t)v); }

static char *put_x10(char *p, uint32_t v10) { p = put_u(p, v10 / 10); *p++ = '.'; return put_u(p, v10 % 10); }

static void send_line(char *end)          /* the line was written into tx[] from 0; start sending it */
{
  *end++ = '\r'; *end++ = '\n';
  tx_len = (unsigned)(end - tx); tx_head = 0;
}

static void flush(void) { while (tx_head < tx_len) pump(); while (UART_STATUS & 1) ; }

static uint32_t bcd4(uint32_t v)
{
  if (v > 9999) v = 9999;
  return (v / 1000) << 12 | (v / 100 % 10) << 8 | (v / 10 % 10) << 4 | v % 10;
}

/* 1024 - duty for one sample, as audio_pwm.v computes it (the gain is 16 throughout) */
static inline uint32_t low_of(int32_t y)
{
  int32_t level = (y * 16) >> 8;
  int32_t duty = 512 + (level >> 4);
  if (duty < 1) duty = 1;
  if (duty > 1022) duty = 1022;
  return (uint32_t)(1024 - duty);
}

static void selftest(void)
{
  static const int32_t v[2] = { 16384, -16384 };
  uint32_t low10[2], per[2], cyc[2];
  for (int i = 0; i < 2; i++) {
    A_DATA = (uint32_t)v[i];
    uint32_t t = rd_cycle();
    while (rd_cycle() - t < 4096) ;          /* let the PWM take the new duty (it does at the end of a period) */
    uint32_t p0 = A_MODPER, l0 = A_MODLOW, t0 = rd_cycle();
    while (rd_cycle() - t0 < selftest_cyc) ;
    uint32_t p1 = A_MODPER, l1 = A_MODLOW, t1 = rd_cycle();
    per[i] = p1 - p0; cyc[i] = t1 - t0;
    low10[i] = per[i] ? (((uint32_t)(l1 - l0) * 10 + per[i] / 2) / per[i]) : 0;
  }
  A_DATA = 0;
  char *p = put_s(tx, "pwm selftest +16384: low/per=");
  p = put_x10(p, low10[0]); p = put_s(p, " (expect 448.0) per="); p = put_u(p, per[0]);
  p = put_s(p, " in "); p = put_u(p, cyc[0]); p = put_s(p, " clk; -16384: low/per=");
  p = put_x10(p, low10[1]); p = put_s(p, " (expect 576.0) per="); p = put_u(p, per[1]);
  p = put_s(p, " in "); p = put_u(p, cyc[1]); p = put_s(p, " clk (expect clk/1024)");
  send_line(p);
  flush();
}

int main(void)
{
  /* crt.S clears .bss; the kernels' tables are set up as audio_fir.c's main does */
  GPIO_DIR = 0xFFFFFFFFu;
  GPIO_OUT = 0;
  tx_head = tx_len = 0;
  hs[0] = 0;
  for (int k = 0; k < AUDIO_TAPS; k++) hs[k + 1] = audio_h[k];
  hs[AUDIO_TAPS + 1] = hs[AUDIO_TAPS + 2] = hs[AUDIO_TAPS + 3] = 0;
  AR_CFG(0, 4);
  AR_CFG(1, 4);
  for (int i = 0; i < 2 * AUDIO_TAPS + 4; i++) ring[i] = 0;

  A_CTRL = 0;                                /* mic and amp off */
  A_GAIN = 16;                               /* the reset value, -24 dBFS */
  char *p = put_s(tx, "BRV32P audio: FIR 32 taps, both kernels per sample");
  send_line(p);
  flush();
  selftest();

  A_CTRL = 1;                                /* mic on; the amp waits for the first sample and SW2 */
  A_STATUS = 1u << 8;                        /* clear any overflow */
  int w = 0, mic_running = 0;
  uint32_t n = 0, sp = 0, sd = 0, mp = 0, md = 0, diff = 0, ovf = 0;
  int32_t xmin = 32767, xmax = -32768, xsum = 0;
  uint32_t fw_low = 0;
  uint32_t t_win = rd_cycle(), per0 = A_MODPER, low0 = A_MODLOW, pul0 = A_PINPUL;
  uint32_t prod0 = A_STATUS >> 16;
  uint32_t sw = 0, led = 0;
  for (;;) {
    pump();
    uint32_t st = A_STATUS;
    if (st & (1u << 8)) { ovf = 1; A_STATUS = 1u << 8; }
    if ((st & 0x1Fu) == 0) continue;
    int16_t x = (int16_t)A_DATA;
    ring[w] = x;
    ring[w + AUDIO_TAPS] = x;
    w = (w + 1 == AUDIO_TAPS) ? 0 : w + 1;   /* the oldest sample is now at w */
    uint32_t t0 = rd_cycle();
    int16_t yp = k_plain(ring + w, w);
    uint32_t t1 = rd_cycle();
    int16_t yd = k_dsp(ring + w, w);
    uint32_t t2 = rd_cycle();
    int16_t y = (sw & 2) ? x : (sw & 1) ? yd : yp;
    A_DATA = (uint32_t)(int32_t)y;
    fw_low += low_of(y);
    uint32_t cp = t1 - t0, cd = t2 - t1;
    sp += cp; sd += cd;
    if (cp > mp) mp = cp;
    if (cd > md) md = cd;
    diff += (yp != yd);
    if (x < xmin) xmin = x;
    if (x > xmax) xmax = x;
    xsum += x;
    if (!mic_running) mic_running = 1;
    if (++n < n_report) continue;

    /* one report line per N_REPORT samples */
    uint32_t t_now = rd_cycle(), per1 = A_MODPER, low1 = A_MODLOW, pul1 = A_PINPUL, prod1 = A_STATUS >> 16;
    uint32_t win = t_now - t_win, per = per1 - per0;
    uint32_t prod = (prod1 - prod0) & 0xFFFFu;
    uint32_t cps10 = (((uint32_t)win * 10 + n / 2) / n);
    uint32_t p10 = (((uint32_t)sp * 10 + n / 2) / n), d10 = (((uint32_t)sd * 10 + n / 2) / n);
    uint32_t lpp10 = per ? (((uint32_t)(low1 - low0) * 10 + per / 2) / per) : 0;
    uint32_t fw10 = (((uint32_t)fw_low * 10 + n / 2) / n);
    if (tx_head >= tx_len) {                 /* the last line has gone out */
      p = put_s(tx, "aud n="); p = put_u(p, n);
      p = put_s(p, " hw="); p = put_u(p, prod);
      p = put_s(p, " cyc/smp="); p = put_x10(p, cps10);
      p = put_s(p, " ovf="); p = put_u(p, ovf);
      p = put_s(p, " plain="); p = put_x10(p, p10);
      p = put_s(p, " dsp="); p = put_x10(p, d10);
      p = put_s(p, " maxp="); p = put_u(p, mp);
      p = put_s(p, " maxd="); p = put_u(p, md);
      p = put_s(p, " diff="); p = put_u(p, diff);
      p = put_s(p, " x="); p = put_i(p, xmin); p = put_s(p, ".."); p = put_i(p, xmax);
      p = put_s(p, " mean="); p = put_i(p, xsum / (int32_t)n);
      p = put_s(p, (sw & 2) ? " out=byp" : (sw & 1) ? " out=dsp" : " out=fir");
      p = put_s(p, " amp="); p = put_u(p, (sw >> 2) & 1);
      p = put_s(p, " per="); p = put_u(p, per);
      p = put_s(p, " low/per="); p = put_x10(p, lpp10);
      p = put_s(p, " fw="); p = put_x10(p, fw10);
      p = put_s(p, " pins="); p = put_u(p, pul1 - pul0);
      send_line(p);
    }
    led ^= 1u;                               /* LED0 toggles once per report */
    GPIO_OUT = bcd4(((sw & 1) ? d10 : p10) / 10) << 16 | led;
    sw = GPIO_IN & 7u;
    A_CTRL = 1u | (mic_running && (sw & 4) ? 2u : 0u);
    n = sp = sd = mp = md = diff = ovf = 0; xmin = 32767; xmax = -32768; xsum = 0; fw_low = 0;
    t_win = rd_cycle(); per0 = A_MODPER; low0 = A_MODLOW; pul0 = A_PINPUL; prod0 = A_STATUS >> 16;
  }
}

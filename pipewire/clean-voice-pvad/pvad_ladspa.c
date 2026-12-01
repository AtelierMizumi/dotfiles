#define _POSIX_C_SOURCE 200809L

#include <fftw3.h>
#include <ladspa.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

#define PVAD_UNIQUE_ID 5842101UL
#define PVAD_SAMPLE_RATE 48000U
#define PVAD_NFFT_48K 1024
#define PVAD_SPEC_48K 513
#define PVAD_WIN_48K 960
#define PVAD_HOP_48K 480
#define PVAD_FIR_TAPS 15
#define PVAD_FIR_HIST (PVAD_FIR_TAPS - 1)
#define PVAD_HOP_16K 160
#define PVAD_WIN_16K 400
#define PVAD_NFFT_16K 512
#define PVAD_SPEC_16K 257
#define PVAD_MEL_BINS 40
#define PVAD_HIDDEN_DIM 64
#define PVAD_GATES_DIM (PVAD_HIDDEN_DIM * 4)
#define PVAD_PROFILE_BYTES 300560UL
#define PVAD_PROFILE_FLOATS ((PVAD_PROFILE_BYTES - 32UL) / sizeof(float))

enum {
    PORT_AUDIO_IN = 0,
    PORT_AUDIO_OUT = 1,
    PORT_OPEN_THRESH = 2,
    PORT_CLOSE_THRESH = 3,
    PORT_HOLD_MS = 4,
    PORT_FLOOR_DB = 5,
    PORT_NOISE_SUPP = 6,
    PORT_NOISE_FLOOR = 7,
    PORT_BYPASS = 8,
    PORT_TARGET_PROB = 9,
    PORT_COUNT = 10
};

typedef struct {
    float mel_mean[PVAD_MEL_BINS];
    float mel_inv_std[PVAD_MEL_BINS];
    float w0_x[PVAD_MEL_BINS * PVAD_GATES_DIM];
    float r0[PVAD_HIDDEN_DIM * PVAD_GATES_DIM];
    float b0_eff[PVAD_GATES_DIM];
    float w1[PVAD_HIDDEN_DIM * PVAD_GATES_DIM];
    float r1[PVAD_HIDDEN_DIM * PVAD_GATES_DIM];
    float b1[PVAD_GATES_DIM];
    float wd[PVAD_HIDDEN_DIM * PVAD_HIDDEN_DIM];
    float bd[PVAD_HIDDEN_DIM];
    float wc[PVAD_HIDDEN_DIM * 3];
    float bc[3];
    float bg_mag_48k[PVAD_SPEC_48K];
    float mel_w_T[PVAD_MEL_BINS][PVAD_SPEC_16K];
} PvadProfile;

typedef struct {
    /* Connected LADSPA ports */
    const LADSPA_Data *port_in;
    LADSPA_Data *port_out;
    const LADSPA_Data *port_open_thresh;
    const LADSPA_Data *port_close_thresh;
    const LADSPA_Data *port_hold_ms;
    const LADSPA_Data *port_floor_db;
    const LADSPA_Data *port_noise_supp;
    const LADSPA_Data *port_noise_floor;
    const LADSPA_Data *port_bypass;
    LADSPA_Data *port_prob;

    unsigned long sample_rate;
    int profile_loaded;
    int has_bg_profile;

    PvadProfile prof;

    /* Precomputed windows & FIR */
    float win960[PVAD_WIN_48K];
    float hann400[PVAD_WIN_16K];
    float fir_taps[PVAD_FIR_TAPS];

    /* FFTW buffers and plans (aligned, created in instantiate) */
    float *fft48_in;
    fftwf_complex *fft48_out;
    fftwf_plan plan48_fwd;
    fftwf_plan plan48_inv;

    float *fft16_in;
    fftwf_complex *fft16_out;
    fftwf_plan plan16_fwd;

    /* Streaming audio buffers */
    float in_ring[PVAD_WIN_48K];
    float in_hop[PVAD_HOP_48K];
    float out_fifo[PVAD_HOP_48K];
    float ola_tail[PVAD_HOP_48K];
    float fir_hist[PVAD_FIR_HIST];
    float fir_work[PVAD_FIR_HIST + PVAD_HOP_48K];
    float den48[PVAD_HOP_48K];
    float den16[PVAD_HOP_16K];
    float pvad_pre[PVAD_WIN_16K];
    float cur_bg_mag[PVAD_SPEC_48K];
    float spec_gain[PVAD_SPEC_48K];

    /* LSTM + gate state */
    float h0[PVAD_HIDDEN_DIM];
    float c0[PVAD_HIDDEN_DIM];
    float h1[PVAD_HIDDEN_DIM];
    float c1[PVAD_HIDDEN_DIM];
    float prev_16k;
    float p_smooth;
    float cur_gain;
    int hop_pos;
    int gate_open;
    int hang_frames;
} PvadState;

static inline float clampf(float x, float lo, float hi) {
    if (!isfinite(x)) return lo;
    return x < lo ? lo : (x > hi ? hi : x);
}

static inline float sigmoidf(float x) {
    if (x >= 16.0f) return 1.0f;
    if (x <= -16.0f) return 0.0f;
    return 1.0f / (1.0f + expf(-x));
}

static void init_windows_and_fir(PvadState *st) {
    for (int n = 0; n < PVAD_WIN_48K; n++) {
        st->win960[n] = sinf((float)(M_PI * ((double)n + 0.5) / (double)PVAD_WIN_48K));
    }
    for (int n = 0; n < PVAD_WIN_16K; n++) {
        st->hann400[n] = 0.5f - 0.5f * cosf((float)(2.0 * M_PI * (double)n / (double)PVAD_WIN_16K));
    }
    const int mid = PVAD_FIR_TAPS / 2;
    const double fc = 7200.0 / 48000.0;
    double sum = 0.0;
    double tmp[PVAD_FIR_TAPS];
    for (int k = 0; k < PVAD_FIR_TAPS; k++) {
        int d = k - mid;
        double sinc = (d == 0) ? (2.0 * fc) : (sin(2.0 * M_PI * fc * (double)d) / (M_PI * (double)d));
        double hann = 0.5 - 0.5 * cos(2.0 * M_PI * (double)k / (double)(PVAD_FIR_TAPS - 1));
        tmp[k] = sinc * hann;
        sum += tmp[k];
    }
    for (int k = 0; k < PVAD_FIR_TAPS; k++) {
        st->fir_taps[k] = (float)(tmp[k] / sum);
    }
}

static void reset_runtime_state(PvadState *st) {
    memset(st->in_ring, 0, sizeof(st->in_ring));
    memset(st->in_hop, 0, sizeof(st->in_hop));
    memset(st->out_fifo, 0, sizeof(st->out_fifo));
    memset(st->ola_tail, 0, sizeof(st->ola_tail));
    memset(st->fir_hist, 0, sizeof(st->fir_hist));
    memset(st->pvad_pre, 0, sizeof(st->pvad_pre));
    memset(st->h0, 0, sizeof(st->h0));
    memset(st->c0, 0, sizeof(st->c0));
    memset(st->h1, 0, sizeof(st->h1));
    memset(st->c1, 0, sizeof(st->c1));

    for (int k = 0; k < PVAD_SPEC_48K; k++) {
        st->cur_bg_mag[k] = st->prof.bg_mag_48k[k];
        st->spec_gain[k] = st->has_bg_profile ? 0.10f : 1.0f;
    }
    st->prev_16k = 0.0f;
    st->p_smooth = 0.0f;
    st->cur_gain = 0.05f;
    st->hop_pos = 0;
    st->gate_open = 0;
    st->hang_frames = 0;
}

static int load_profile_file(PvadState *st, const char *path) {
    if (!path || !path[0]) return 0;

    FILE *fp = fopen(path, "rb");
    if (!fp) return 0;

    if (fseek(fp, 0, SEEK_END) != 0) {
        fclose(fp);
        return 0;
    }
    long sz = ftell(fp);
    if (sz != (long)PVAD_PROFILE_BYTES || fseek(fp, 0, SEEK_SET) != 0) {
        fclose(fp);
        return 0;
    }

    uint8_t hdr[32];
    if (fread(hdr, 1, 32, fp) != 32) {
        fclose(fp);
        return 0;
    }
    if (memcmp(hdr, "CVPVAD01", 8) != 0) {
        fclose(fp);
        return 0;
    }

    uint32_t meta[6];
    memcpy(meta, hdr + 8, sizeof(meta));
    if (meta[0] != 1U || meta[1] != PVAD_SAMPLE_RATE || meta[2] != PVAD_NFFT_48K ||
        meta[3] != PVAD_MEL_BINS || meta[4] != PVAD_HIDDEN_DIM) {
        fclose(fp);
        return 0;
    }

    float *buf = (float *)malloc(PVAD_PROFILE_FLOATS * sizeof(float));
    if (!buf) {
        fclose(fp);
        return 0;
    }
    if (fread(buf, sizeof(float), PVAD_PROFILE_FLOATS, fp) != PVAD_PROFILE_FLOATS) {
        free(buf);
        fclose(fp);
        return 0;
    }
    fclose(fp);

    for (size_t i = 0; i < PVAD_PROFILE_FLOATS; i++) {
        if (!isfinite(buf[i])) {
            free(buf);
            return 0;
        }
    }

    size_t off = 0;
    #define COPY_ARR(dst, count) \
        do { memcpy((dst), buf + off, (count) * sizeof(float)); off += (count); } while (0)

    COPY_ARR(st->prof.mel_mean, PVAD_MEL_BINS);
    COPY_ARR(st->prof.mel_inv_std, PVAD_MEL_BINS);
    COPY_ARR(st->prof.w0_x, PVAD_MEL_BINS * PVAD_GATES_DIM);
    COPY_ARR(st->prof.r0, PVAD_HIDDEN_DIM * PVAD_GATES_DIM);
    COPY_ARR(st->prof.b0_eff, PVAD_GATES_DIM);
    COPY_ARR(st->prof.w1, PVAD_HIDDEN_DIM * PVAD_GATES_DIM);
    COPY_ARR(st->prof.r1, PVAD_HIDDEN_DIM * PVAD_GATES_DIM);
    COPY_ARR(st->prof.b1, PVAD_GATES_DIM);
    COPY_ARR(st->prof.wd, PVAD_HIDDEN_DIM * PVAD_HIDDEN_DIM);
    COPY_ARR(st->prof.bd, PVAD_HIDDEN_DIM);
    COPY_ARR(st->prof.wc, PVAD_HIDDEN_DIM * 3);
    COPY_ARR(st->prof.bc, 3);
    COPY_ARR(st->prof.bg_mag_48k, PVAD_SPEC_48K);

    /* Transpose mel_weights_40 [257][40] -> mel_w_T[40][257] for unit-stride SIMD */
    const float *mel_raw = buf + off;
    for (int k = 0; k < PVAD_SPEC_16K; k++) {
        for (int m = 0; m < PVAD_MEL_BINS; m++) {
            st->prof.mel_w_T[m][k] = mel_raw[k * PVAD_MEL_BINS + m];
        }
    }
    #undef COPY_ARR

    free(buf);
    st->has_bg_profile = (meta[5] & 1U) ? 1 : 0;
    return 1;
}

static void lstm_step(
    const float *restrict x,
    int x_dim,
    const float *restrict Wx,
    const float *restrict R,
    const float *restrict b,
    float *restrict h,
    float *restrict c
) {
    float gates[PVAD_GATES_DIM];
    for (int j = 0; j < PVAD_GATES_DIM; j++) {
        gates[j] = b[j];
    }
    for (int i = 0; i < x_dim; i++) {
        float xi = x[i];
        const float *row = Wx + i * PVAD_GATES_DIM;
        for (int j = 0; j < PVAD_GATES_DIM; j++) {
            gates[j] += xi * row[j];
        }
    }
    for (int i = 0; i < PVAD_HIDDEN_DIM; i++) {
        float hi = h[i];
        const float *row = R + i * PVAD_GATES_DIM;
        for (int j = 0; j < PVAD_GATES_DIM; j++) {
            gates[j] += hi * row[j];
        }
    }
    for (int j = 0; j < PVAD_HIDDEN_DIM; j++) {
        float ig = sigmoidf(gates[j]);
        float fg = sigmoidf(gates[PVAD_HIDDEN_DIM + j]);
        float cand = tanhf(gates[2 * PVAD_HIDDEN_DIM + j]);
        float og = sigmoidf(gates[3 * PVAD_HIDDEN_DIM + j]);
        float cj = fg * c[j] + ig * cand;
        c[j] = cj;
        h[j] = og * tanhf(cj);
    }
}

static void process_hop(
    PvadState *st,
    float open_th,
    float close_th,
    float hold_ms,
    float floor_db,
    float noise_supp,
    float noise_floor
) {
    /* 1. Slide 960-sample analysis buffer & apply OLA spectral denoiser */
    memmove(st->in_ring, st->in_ring + PVAD_HOP_48K, PVAD_HOP_48K * sizeof(float));
    memcpy(st->in_ring + PVAD_HOP_48K, st->in_hop, PVAD_HOP_48K * sizeof(float));

    for (int n = 0; n < PVAD_WIN_48K; n++) {
        st->fft48_in[n] = st->in_ring[n] * st->win960[n];
    }
    for (int n = PVAD_WIN_48K; n < PVAD_NFFT_48K; n++) {
        st->fft48_in[n] = 0.0f;
    }
    fftwf_execute(st->plan48_fwd);

    if (st->has_bg_profile && noise_supp > 0.001f) {
        for (int k = 0; k < PVAD_SPEC_48K; k++) {
            float re = st->fft48_out[k][0];
            float im = st->fft48_out[k][1];
            float mag = sqrtf(re * re + im * im);

            if (!st->gate_open) {
                float ref = st->prof.bg_mag_48k[k];
                float cur = st->cur_bg_mag[k];
                if (mag > 0.10f * ref) {
                    if (mag < cur) {
                        cur = 0.90f * cur + 0.10f * mag;
                    } else {
                        cur = 0.992f * cur + 0.008f * mag;
                    }
                    float lo = 0.45f * ref;
                    float hi = 1.25f * ref;
                    if (cur < lo) cur = lo;
                    if (cur > hi) cur = hi;
                    st->cur_bg_mag[k] = cur;
                }
            }

            float denom = mag > 1e-8f ? mag : 1e-8f;
            float g = 1.0f - noise_supp * (st->cur_bg_mag[k] / denom);
            if (g < noise_floor) g = noise_floor;
            float sg = 0.60f * st->spec_gain[k] + 0.40f * g;
            st->spec_gain[k] = sg;

            st->fft48_out[k][0] = re * sg;
            st->fft48_out[k][1] = im * sg;
        }
    }

    fftwf_execute(st->plan48_inv);

    const float inv_nfft = 1.0f / (float)PVAD_NFFT_48K;
    for (int n = 0; n < PVAD_HOP_48K; n++) {
        float y = st->fft48_in[n] * inv_nfft * st->win960[n];
        st->den48[n] = st->ola_tail[n] + y;
    }
    for (int n = 0; n < PVAD_HOP_48K; n++) {
        st->ola_tail[n] = st->fft48_in[PVAD_HOP_48K + n] * inv_nfft * st->win960[PVAD_HOP_48K + n];
    }

    /* 2. Causal 48->16 kHz FIR decimation */
    memcpy(st->fir_work, st->fir_hist, PVAD_FIR_HIST * sizeof(float));
    memcpy(st->fir_work + PVAD_FIR_HIST, st->den48, PVAD_HOP_48K * sizeof(float));
    memcpy(st->fir_hist, st->den48 + (PVAD_HOP_48K - PVAD_FIR_HIST), PVAD_FIR_HIST * sizeof(float));

    for (int i = 0; i < PVAD_HOP_16K; i++) {
        const float *p = st->fir_work + i * 3;
        float acc = 0.0f;
        for (int k = 0; k < PVAD_FIR_TAPS; k++) {
            acc += p[k] * st->fir_taps[k];
        }
        st->den16[i] = acc;
    }

    /* 3. Pre-emphasis + 512-pt FFT + 40-bin log-Mel */
    memmove(st->pvad_pre, st->pvad_pre + PVAD_HOP_16K, (PVAD_WIN_16K - PVAD_HOP_16K) * sizeof(float));
    float prev = st->prev_16k;
    float *dst_pre = st->pvad_pre + (PVAD_WIN_16K - PVAD_HOP_16K);
    for (int i = 0; i < PVAD_HOP_16K; i++) {
        float cur = st->den16[i];
        dst_pre[i] = cur - 0.97f * prev;
        prev = cur;
    }
    st->prev_16k = prev;

    for (int n = 0; n < PVAD_WIN_16K; n++) {
        st->fft16_in[n] = st->pvad_pre[n] * st->hann400[n];
    }
    for (int n = PVAD_WIN_16K; n < PVAD_NFFT_16K; n++) {
        st->fft16_in[n] = 0.0f;
    }
    fftwf_execute(st->plan16_fwd);

    float mag16[PVAD_SPEC_16K];
    for (int k = 0; k < PVAD_SPEC_16K; k++) {
        float re = st->fft16_out[k][0];
        float im = st->fft16_out[k][1];
        mag16[k] = sqrtf(re * re + im * im);
    }

    float feat[PVAD_MEL_BINS];
    for (int m = 0; m < PVAD_MEL_BINS; m++) {
        const float *mw = st->prof.mel_w_T[m];
        float sum = 0.0f;
        for (int k = 0; k < PVAD_SPEC_16K; k++) {
            sum += mag16[k] * mw[k];
        }
        feat[m] = (logf(sum + 1e-6f) - st->prof.mel_mean[m]) * st->prof.mel_inv_std[m];
    }

    /* 4. 2-layer LSTM + ReLU dense + 3-class softmax */
    lstm_step(feat, PVAD_MEL_BINS, st->prof.w0_x, st->prof.r0, st->prof.b0_eff, st->h0, st->c0);
    lstm_step(st->h0, PVAD_HIDDEN_DIM, st->prof.w1, st->prof.r1, st->prof.b1, st->h1, st->c1);

    float dense[PVAD_HIDDEN_DIM];
    for (int j = 0; j < PVAD_HIDDEN_DIM; j++) {
        dense[j] = st->prof.bd[j];
    }
    for (int i = 0; i < PVAD_HIDDEN_DIM; i++) {
        float hi = st->h1[i];
        const float *row = st->prof.wd + i * PVAD_HIDDEN_DIM;
        for (int j = 0; j < PVAD_HIDDEN_DIM; j++) {
            dense[j] += hi * row[j];
        }
    }
    for (int j = 0; j < PVAD_HIDDEN_DIM; j++) {
        if (dense[j] < 0.0f) dense[j] = 0.0f;
    }

    float logits[3] = {st->prof.bc[0], st->prof.bc[1], st->prof.bc[2]};
    for (int i = 0; i < PVAD_HIDDEN_DIM; i++) {
        float di = dense[i];
        const float *row = st->prof.wc + i * 3;
        logits[0] += di * row[0];
        logits[1] += di * row[1];
        logits[2] += di * row[2];
    }
    float max_l = logits[0];
    if (logits[1] > max_l) max_l = logits[1];
    if (logits[2] > max_l) max_l = logits[2];
    float e0 = expf(logits[0] - max_l);
    float e1 = expf(logits[1] - max_l);
    float e2 = expf(logits[2] - max_l);
    float p_tss = e0 / (e0 + e1 + e2);

    /* Guard against LSTM startup/silence transients when denoised audio is < -55 dBFS */
    double den_sq = 0.0;
    for (int n = 0; n < PVAD_HOP_48K; n++) {
        den_sq += (double)st->den48[n] * (double)st->den48[n];
    }
    float den_rms = sqrtf((float)(den_sq / (double)PVAD_HOP_48K));
    if (den_rms < 0.00178f) {
        p_tss *= (den_rms / 0.00178f);
    }

    /* 5. Smoothed hysteresis + hangover gate */
    if (p_tss > st->p_smooth) {
        st->p_smooth = 0.55f * p_tss + 0.45f * st->p_smooth;
    } else {
        st->p_smooth = 0.35f * p_tss + 0.65f * st->p_smooth;
    }

    int hold_frames = (int)lroundf(hold_ms * 0.1f);
    if (hold_frames < 0) hold_frames = 0;

    if (st->p_smooth >= open_th) {
        st->gate_open = 1;
        st->hang_frames = hold_frames;
    } else if (st->gate_open) {
        if (st->p_smooth >= close_th) {
            st->hang_frames = hold_frames;
        } else if (st->hang_frames > 0) {
            st->hang_frames--;
        } else {
            st->gate_open = 0;
        }
    }

    float floor_lin = powf(10.0f, floor_db / 20.0f);
    float target_gain = st->gate_open ? 1.0f : floor_lin;
    const float coeff_atk = 1.0f - expf(-1.0f / (0.015f * (float)PVAD_SAMPLE_RATE));
    const float coeff_rel = 1.0f - expf(-1.0f / (0.160f * (float)PVAD_SAMPLE_RATE));
    float g = st->cur_gain;

    for (int n = 0; n < PVAD_HOP_48K; n++) {
        float c = (target_gain > g) ? coeff_atk : coeff_rel;
        g += c * (target_gain - g);
        st->out_fifo[n] = st->den48[n] * g;
    }
    st->cur_gain = g;
}

static LADSPA_Handle pvad_instantiate(
    const LADSPA_Descriptor *descriptor,
    unsigned long sample_rate
) {
    (void)descriptor;
    if (sample_rate != PVAD_SAMPLE_RATE) {
        return NULL;
    }

    PvadState *st = (PvadState *)calloc(1, sizeof(PvadState));
    if (!st) return NULL;
    st->sample_rate = sample_rate;

    st->fft48_in = fftwf_alloc_real(PVAD_NFFT_48K);
    st->fft48_out = fftwf_alloc_complex(PVAD_SPEC_48K);
    st->fft16_in = fftwf_alloc_real(PVAD_NFFT_16K);
    st->fft16_out = fftwf_alloc_complex(PVAD_SPEC_16K);
    if (!st->fft48_in || !st->fft48_out || !st->fft16_in || !st->fft16_out) {
        fftwf_free(st->fft48_in);
        fftwf_free(st->fft48_out);
        fftwf_free(st->fft16_in);
        fftwf_free(st->fft16_out);
        free(st);
        return NULL;
    }

    st->plan48_fwd = fftwf_plan_dft_r2c_1d(PVAD_NFFT_48K, st->fft48_in, st->fft48_out, FFTW_ESTIMATE);
    st->plan48_inv = fftwf_plan_dft_c2r_1d(PVAD_NFFT_48K, st->fft48_out, st->fft48_in, FFTW_ESTIMATE);
    st->plan16_fwd = fftwf_plan_dft_r2c_1d(PVAD_NFFT_16K, st->fft16_in, st->fft16_out, FFTW_ESTIMATE);
    if (!st->plan48_fwd || !st->plan48_inv || !st->plan16_fwd) {
        if (st->plan48_fwd) fftwf_destroy_plan(st->plan48_fwd);
        if (st->plan48_inv) fftwf_destroy_plan(st->plan48_inv);
        if (st->plan16_fwd) fftwf_destroy_plan(st->plan16_fwd);
        fftwf_free(st->fft48_in);
        fftwf_free(st->fft48_out);
        fftwf_free(st->fft16_in);
        fftwf_free(st->fft16_out);
        free(st);
        return NULL;
    }

    init_windows_and_fir(st);

    const char *env_path = getenv("CLEAN_VOICE_PVAD_PROFILE");
    if (env_path && env_path[0]) {
        st->profile_loaded = load_profile_file(st, env_path);
    } else {
        const char *home = getenv("HOME");
        if (home && home[0]) {
            char fallback[4096];
            int n = snprintf(fallback, sizeof(fallback), "%s/.local/state/clean-voice-mic/pvad-profile.bin", home);
            if (n > 0 && (size_t)n < sizeof(fallback)) {
                st->profile_loaded = load_profile_file(st, fallback);
            }
        }
    }

    reset_runtime_state(st);
    return (LADSPA_Handle)st;
}

static void pvad_connect_port(
    LADSPA_Handle instance,
    unsigned long port,
    LADSPA_Data *data_location
) {
    PvadState *st = (PvadState *)instance;
    if (!st) return;
    switch (port) {
        case PORT_AUDIO_IN: st->port_in = data_location; break;
        case PORT_AUDIO_OUT: st->port_out = data_location; break;
        case PORT_OPEN_THRESH: st->port_open_thresh = data_location; break;
        case PORT_CLOSE_THRESH: st->port_close_thresh = data_location; break;
        case PORT_HOLD_MS: st->port_hold_ms = data_location; break;
        case PORT_FLOOR_DB: st->port_floor_db = data_location; break;
        case PORT_NOISE_SUPP: st->port_noise_supp = data_location; break;
        case PORT_NOISE_FLOOR: st->port_noise_floor = data_location; break;
        case PORT_BYPASS: st->port_bypass = data_location; break;
        case PORT_TARGET_PROB: st->port_prob = data_location; break;
        default: break;
    }
}

static void pvad_activate(LADSPA_Handle instance) {
    PvadState *st = (PvadState *)instance;
    if (!st) return;
    reset_runtime_state(st);
}

static void pvad_run(LADSPA_Handle instance, unsigned long sample_count) {
    PvadState *st = (PvadState *)instance;
    if (!st || !st->port_in || !st->port_out) return;

    const float *in_buf = st->port_in;
    float *out_buf = st->port_out;

    float bypass = st->port_bypass ? *st->port_bypass : 0.0f;
    if (!st->profile_loaded || (isfinite(bypass) && bypass >= 0.5f)) {
        if (out_buf != in_buf && sample_count > 0) {
            memmove(out_buf, in_buf, sample_count * sizeof(float));
        }
        if (st->port_prob) *st->port_prob = 1.0f;
        return;
    }

    float open_th = clampf(st->port_open_thresh ? *st->port_open_thresh : 0.42f, 0.05f, 0.95f);
    float close_th = clampf(st->port_close_thresh ? *st->port_close_thresh : 0.24f, 0.02f, open_th);
    float hold_ms = clampf(st->port_hold_ms ? *st->port_hold_ms : 320.0f, 0.0f, 1500.0f);
    float floor_db = clampf(st->port_floor_db ? *st->port_floor_db : -26.0f, -60.0f, 0.0f);
    float noise_supp = clampf(st->port_noise_supp ? *st->port_noise_supp : 1.35f, 0.0f, 3.0f);
    float noise_floor = clampf(st->port_noise_floor ? *st->port_noise_floor : 0.06f, 0.01f, 1.0f);

    for (unsigned long n = 0; n < sample_count; n++) {
        float x = in_buf[n];
        if (!isfinite(x)) x = 0.0f;
        out_buf[n] = st->out_fifo[st->hop_pos];
        st->in_hop[st->hop_pos] = x;
        st->hop_pos++;
        if (st->hop_pos == PVAD_HOP_48K) {
            process_hop(st, open_th, close_th, hold_ms, floor_db, noise_supp, noise_floor);
            st->hop_pos = 0;
        }
    }

    if (st->port_prob) {
        *st->port_prob = st->p_smooth;
    }
}

static void pvad_cleanup(LADSPA_Handle instance) {
    PvadState *st = (PvadState *)instance;
    if (!st) return;
    if (st->plan48_fwd) fftwf_destroy_plan(st->plan48_fwd);
    if (st->plan48_inv) fftwf_destroy_plan(st->plan48_inv);
    if (st->plan16_fwd) fftwf_destroy_plan(st->plan16_fwd);
    fftwf_free(st->fft48_in);
    fftwf_free(st->fft48_out);
    fftwf_free(st->fft16_in);
    fftwf_free(st->fft16_out);
    free(st);
}

static const LADSPA_PortDescriptor g_port_descriptors[PORT_COUNT] = {
    LADSPA_PORT_INPUT | LADSPA_PORT_AUDIO,
    LADSPA_PORT_OUTPUT | LADSPA_PORT_AUDIO,
    LADSPA_PORT_INPUT | LADSPA_PORT_CONTROL,
    LADSPA_PORT_INPUT | LADSPA_PORT_CONTROL,
    LADSPA_PORT_INPUT | LADSPA_PORT_CONTROL,
    LADSPA_PORT_INPUT | LADSPA_PORT_CONTROL,
    LADSPA_PORT_INPUT | LADSPA_PORT_CONTROL,
    LADSPA_PORT_INPUT | LADSPA_PORT_CONTROL,
    LADSPA_PORT_INPUT | LADSPA_PORT_CONTROL,
    LADSPA_PORT_OUTPUT | LADSPA_PORT_CONTROL,
};

static const char *const g_port_names[PORT_COUNT] = {
    "Audio In",
    "Audio Out",
    "Open Threshold",
    "Close Threshold",
    "Hold (ms)",
    "Floor (dB)",
    "Noise Suppression",
    "Noise Floor",
    "Bypass",
    "Target Prob",
};

static const LADSPA_PortRangeHint g_port_range_hints[PORT_COUNT] = {
    {0, 0.0f, 0.0f},
    {0, 0.0f, 0.0f},
    {LADSPA_HINT_BOUNDED_BELOW | LADSPA_HINT_BOUNDED_ABOVE | LADSPA_HINT_DEFAULT_MIDDLE, 0.05f, 0.95f},
    {LADSPA_HINT_BOUNDED_BELOW | LADSPA_HINT_BOUNDED_ABOVE | LADSPA_HINT_DEFAULT_LOW, 0.02f, 0.90f},
    {LADSPA_HINT_BOUNDED_BELOW | LADSPA_HINT_BOUNDED_ABOVE | LADSPA_HINT_DEFAULT_LOW, 0.0f, 1500.0f},
    {LADSPA_HINT_BOUNDED_BELOW | LADSPA_HINT_BOUNDED_ABOVE | LADSPA_HINT_DEFAULT_MIDDLE, -60.0f, 0.0f},
    {LADSPA_HINT_BOUNDED_BELOW | LADSPA_HINT_BOUNDED_ABOVE | LADSPA_HINT_DEFAULT_MIDDLE, 0.0f, 3.0f},
    {LADSPA_HINT_BOUNDED_BELOW | LADSPA_HINT_BOUNDED_ABOVE | LADSPA_HINT_DEFAULT_LOW, 0.01f, 1.0f},
    {LADSPA_HINT_TOGGLED | LADSPA_HINT_DEFAULT_0, 0.0f, 1.0f},
    {LADSPA_HINT_BOUNDED_BELOW | LADSPA_HINT_BOUNDED_ABOVE, 0.0f, 1.0f},
};

static const LADSPA_Descriptor g_descriptor = {
    .UniqueID = PVAD_UNIQUE_ID,
    .Label = "clean_voice_pvad_mono",
    .Properties = LADSPA_PROPERTY_HARD_RT_CAPABLE,
    .Name = "Clean Voice Personal VAD + Spectral Gate (Mono)",
    .Maker = "dotfiles",
    .Copyright = "MIT",
    .PortCount = PORT_COUNT,
    .PortDescriptors = g_port_descriptors,
    .PortNames = g_port_names,
    .PortRangeHints = g_port_range_hints,
    .ImplementationData = NULL,
    .instantiate = pvad_instantiate,
    .connect_port = pvad_connect_port,
    .activate = pvad_activate,
    .run = pvad_run,
    .run_adding = NULL,
    .set_run_adding_gain = NULL,
    .deactivate = NULL,
    .cleanup = pvad_cleanup,
};

const LADSPA_Descriptor *ladspa_descriptor(unsigned long index) {
    if (index == 0) return &g_descriptor;
    return NULL;
}

#include "fir_demo.h"
#include "fir_general.h"

void print_str(const char *s);
#define UART_DATA (*(volatile uint32_t *)0x40010000u)
#define UART_STATUS (*(volatile uint32_t *)0x40010004u)

static int16_t quantize(int64_t a)
{
    int64_t q = a >> 15;
    uint32_t rem = (uint32_t)a & 32767u;
    if (rem > 16384u || (rem == 16384u && (q & 1))) ++q;
    if (q > 32767) return 32767;
    if (q < -32768) return -32768;
    return (int16_t)q;
}

int16_t fir_reference_q15(const int16_t *in, const int16_t *coeff, uint32_t index)
{
    int64_t a=0;
    for(uint32_t j=0;j<82 && j<=index;j++) a+=(int32_t)in[index-j]*(int32_t)coeff[j];
    return quantize(a);
}

void fir_restore_demo_if_needed(void)
{
    const uint32_t *original=fir_demo_coeff_get();
    if(FIR_CTRL & FIR_CTRL_GENERAL) {fir_load_coeffs(original);return;}
    for(unsigned i=0;i<41;i++)
        if((uint16_t)FIR_COEFF(i)!=(uint16_t)original[i]) {fir_load_coeffs(original);return;}
}

static void print_uint(const char *label, uint32_t value)
{
    char line[64], digits[10];
    unsigned k=0, n=0;
    while (*label) line[k++]=*label++;
    do { digits[n++]=(char)('0'+value%10u); value/=10u; } while(value);
    while(n) line[k++]=digits[--n];
    line[k]=0; print_str(line);
}

/* C's bit-exact convolution is a second implementation of the RTL arithmetic.
   RRMSE against an unrounded reference is a separate host/simulation check. */
void fir_general_demo(void)
{
#ifdef FW_GENERAL_SELFTEST
    /* Shorter CPU simulation still crosses the 82nd tap; RTL scoreboards
       separately cover 512 samples, stalls and all arithmetic boundaries. */
    enum { N=96 };
#else
    enum { N=256 };
#endif
    int16_t coeff[82], in[N], out[N];
    uint32_t i,maxerr=0;
    for(i=0;i<82;i++) coeff[i]=(int16_t)((int)(i*173u%2001u)-1000);
    for(i=0;i<N;i++) in[i]=(int16_t)((int)(i*113u%28001u)-14000);
    print_str("GENERAL FIR: 82 independent coefficients");
    print_uint("GENERAL samples=",N);
    if(fir_load_coeffs_general(coeff) || fir_run_custom(in,out,N)) {
        print_str("GENERAL FIR FAIL: unsupported image, busy or DMA timeout"); return;
    }
    for(i=0;i<N;i++) {
        int d;
        d=(int)out[i]-(int)fir_reference_q15(in,coeff,i);
        if(d<0) d=-d;
        if((uint32_t)d>maxerr) maxerr=(uint32_t)d;
    }
    print_uint("GENERAL maxerr_lsb=",maxerr);
    print_uint("GENERAL steady_samples=",FIR_P_STEADY_SAMPLES);
    print_uint("GENERAL steady_MAC_cycles=",FIR_P_STEADY_CYC);
    print_str(maxerr ? "GENERAL FIR FAIL" : "GENERAL FIR PASS");
    fir_load_coeffs(fir_demo_coeff_get());
}

static int read_hex(unsigned digits, uint32_t *result)
{
    unsigned count=0;
    uint32_t value=0;
    while(count<digits) {
        unsigned timeout=1000000u, c, nibble;
        while(!(UART_STATUS&2u) && --timeout) { }
        if(!timeout) return -1;
        c=UART_DATA&255u;
        if(c=='\r' || c=='\n' || c==' ' || c=='\t') continue;
        if(c>='0' && c<='9') nibble=c-'0';
        else if(c>='a' && c<='f') nibble=c-'a'+10u;
        else if(c>='A' && c<='F') nibble=c-'A'+10u;
        else return -1;
        value=(value<<4)|nibble; ++count;
    }
    *result=value; return 0;
}

static uint32_t crc_byte(uint32_t crc, unsigned byte)
{
    crc^=byte;
    for(unsigned bit=0;bit<8;bit++) crc=(crc>>1)^((0u-(crc&1u))&0xedb88320u);
    return crc;
}

/* Protocol: c -> READY, 82 four-hex-digit signed Q1.15 words (ACK each),
   then eight hex CRC32 digits (little-endian word bytes). Only a complete,
   verified frame reaches the MMIO staging bank. An 84-point impulse verifies
   every independent tap and the zero tail before reporting success. */
void fir_coefficients_uart(void)
{
    int16_t coeff[82], in[84], out[84];
    uint32_t i, value, crc=0xffffffffu;
    unsigned symmetric=1;
    if(FIR_STATUS&FIR_ST_BUSY) {print_str("COEFF82 BUSY");return;}
    print_str("COEFF82 READY");
    for(i=0;i<82;i++) {
        if(read_hex(4,&value)) {print_str("COEFF82 ABORT: input");return;}
        coeff[i]=(int16_t)value;
        crc=crc_byte(crc,value&255u);
        crc=crc_byte(crc,value>>8);
        print_uint("COEFF82 ACK ",i);
    }
    if(read_hex(8,&value) || value!=(crc^0xffffffffu)) {
        print_str("COEFF82 ABORT: CRC");return;
    }
    if(fir_load_coeffs_general(coeff)) {print_str("COEFF82 ABORT: unsupported image");return;}
    for(i=0;i<82;i++)
        if((int16_t)FIR_COEFF_FULL(i)!=coeff[i]) {print_str("COEFF82 FAIL: readback");return;}
    // All 82 independent values have been written. Choose the optional
    // four-wide path only when every quantized coefficient pair is equal.
    for(i=0;i<41;i++) if(coeff[i]!=coeff[81-i]) symmetric=0;
    if(symmetric) FIR_CTRL=FIR_CTRL_PACK;
    for(i=0;i<84;i++) in[i]=0;
    in[0]=32767;
    if(fir_run_custom(in,out,84)) {print_str("COEFF82 FAIL: DMA");return;}
    for(i=0;i<84;i++) {
        int16_t want=(i<82)?quantize((int32_t)32767*coeff[i]):0;
        if(out[i]!=want) {print_str("COEFF82 FAIL: impulse");return;}
    }
    print_str(symmetric ? "COEFF82 MODE SYMMETRIC" : "COEFF82 MODE GENERAL");
    print_str("COEFF82 PASS: 82 taps and impulse verified");
}

/* PC-as-sensor timing path permitted by the official Q&A. Configure and
   warm up before READY. After eight input bytes, return four 16-bit results
   directly on UART, little endian. The host timestamps its first sample
   submission and receipt of the matching first output sample. */
void fir_uart_latency(void)
{
    int16_t coeff[82], in[4], out[4];
    unsigned i;
    for(i=0;i<82;i++) coeff[i]=0;
    coeff[0]=16384; coeff[1]=-8192; coeff[81]=4096;
    for(i=0;i<4;i++) in[i]=0;
    if(fir_load_coeffs_general(coeff) || fir_run_custom(in,out,4)) {
        print_str("LATENCY ABORT"); return;
    }
    print_str("LATENCY READY N=4 Q15 h0=16384 h1=-8192 h81=4096");
    for(i=0;i<4;i++) {
        uint32_t word=0;
        for(unsigned b=0;b<2;b++) {
            unsigned timeout=1000000u;
            while(!(UART_STATUS&2u) && --timeout) { }
            if(!timeout) {print_str("LATENCY ABORT");return;}
            word|=(UART_DATA&255u)<<(8*b);
        }
        in[i]=(int16_t)word;
    }
    if(fir_run_custom(in,out,4)) {print_str("LATENCY ABORT");return;}
    for(i=0;i<4;i++) {
        uint16_t word=(uint16_t)out[i];
        for(unsigned b=0;b<2;b++) {
            while(UART_STATUS&8u) { }
            UART_DATA=(word>>(8*b))&255u;
        }
    }
    fir_load_coeffs(fir_demo_coeff_get());
}

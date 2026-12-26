// Asks the card what other apps need: does CUDA start, run programs, and decode H.264 video?
#include <ffnvcodec/dynlink_loader.h>
#include <stdio.h>

int main(void) {
    CudaFunctions *cuda = NULL;
    CuvidFunctions *video = NULL;
    CUdevice card;
    CUcontext context;
    CUmodule module;
    char name[100];
    const char *program = ".version 3.0\n.target sm_30\n.address_size 64\n.visible .entry nothing() { ret; }\n";
    CUVIDDECODECAPS h264 = {.eCodecType = cudaVideoCodec_H264, .eChromaFormat = cudaVideoChromaFormat_420};
    int error;

    if (cuda_load_functions(&cuda, NULL) || cuvid_load_functions(&video, NULL)) {
        puts("The NVIDIA libraries do not load.");
        return 1;
    }
    if ((error = cuda->cuInit(0)) || (error = cuda->cuDeviceGet(&card, 0)) ||
        (error = cuda->cuDeviceGetName(name, sizeof name, card)) ||
        (error = cuda->cuCtxCreate(&context, 0, card)) ||
        (error = cuda->cuModuleLoadData(&module, program))) {
        printf("CUDA does not start, error %d.\n", error);
        return 1;
    }
    if ((error = video->cuvidGetDecoderCaps(&h264)) || !h264.bIsSupported) {
        printf("%s: CUDA works, but no H.264 video decoding (error %d).\n", name, error);
        return 1;
    }
    printf("%s: CUDA works, H.264 video decoding works up to %ux%u.\n", name, h264.nMaxWidth, h264.nMaxHeight);
    return 0;
}

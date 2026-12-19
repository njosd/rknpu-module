#include <stdio.h>
#include <stdlib.h>
#include <rknn_api.h>

int main(int argc, char **argv)
{
    rknn_context context = 0;
    rknn_sdk_version version = {0};
    int result;

    if (argc != 2) {
        fprintf(stderr, "Usage: %s /path/to/user-authorized-model.rknn\n", argv[0]);
        return 2;
    }

    result = rknn_init(&context, (void *)argv[1], 0, 0, NULL);
    if (result != RKNN_SUCC) {
        fprintf(stderr, "rknn_init failed: %d\n", result);
        return 1;
    }

    result = rknn_query(context, RKNN_QUERY_SDK_VERSION, &version, sizeof(version));
    if (result != RKNN_SUCC) {
        fprintf(stderr, "rknn_query(RKNN_QUERY_SDK_VERSION) failed: %d\n", result);
        (void)rknn_destroy(context);
        return 1;
    }

    printf("RKNN API version: %s\n", version.api_version);
    printf("RKNN driver version: %s\n", version.drv_version);

    result = rknn_destroy(context);
    if (result != RKNN_SUCC) {
        fprintf(stderr, "rknn_destroy failed: %d\n", result);
        return 1;
    }

    puts("RKNN Runtime C API initialization/query/destroy smoke test passed.");
    return 0;
}

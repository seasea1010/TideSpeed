#ifndef LIBGOPEED_H
#define LIBGOPEED_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// C ABI of libgopeed.dylib (bind/desktop in the main repo).
// Strings returned by the library are heap allocated and must be released
// with FreeCString.

typedef struct {
    long long r0; // running port, 0 on failure
    char *r1;     // error message, NULL on success
} StartResult;

typedef void (*InvokeResultCallback)(uint64_t request_id, int success, char *payload);
typedef void (*TaskEventCallback)(char *payload);

// Start the in-process runtime. cfg is a JSON StartConfig
// (pkg/rest/model.StartConfig). With apiEnable=false no HTTP server is
// opened; all calls go through InvokeAsync in-process.
StartResult Start(char *cfg);
void Stop(void);

// In-process API dispatch: method/path/query/body mirror the REST API
// (e.g. GET api/v1/tasks). The callback fires exactly once, on an
// unspecified thread, with a JSON result envelope {"code":0,"data":...}
// on success or an error message on failure. Payload ownership passes to
// the caller (FreeCString).
void InvokeAsync(char *method, char *path, char *query, char *body,
                 unsigned long long request_id, uintptr_t callback);

// Task event subscription. mask bits: 1=done, 2=error, 64=virustotal.
// Passing mask 0 unsubscribes. Payload is a JSON object; ownership passes
// to the caller (FreeCString).
void SubscribeTaskEvents(unsigned long long mask, uintptr_t callback);

void FreeCString(char *value);

#ifdef __cplusplus
}
#endif

#endif

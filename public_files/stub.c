/* Stands in for the native library of Blazium Games. It writes down what the engine calls. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#ifdef _WIN32
#define API __declspec(dllexport)
#else
#define API __attribute__((visibility("default")))
#endif
static void note(const char *name, const char *value) {
	FILE *file = fopen(getenv("STUB_LOG"), "ab");
	if (file) {
		fprintf(file, "%s|%s\n", name, value ? value : "");
		fclose(file);
	}
}
API int BlaziumAPI_InitFlat(void *error) { note("InitFlat", ""); return 0; }
API void BlaziumAPI_Shutdown(void) { note("Shutdown", ""); }
API void BlaziumAPI_RunCallbacks(void) {}
#ifndef OLD
API const char *BlaziumAPI_SetUserDir(const char *path) { note("SetUserDir", path); return "{\"ok\":true}"; }
#endif
API const char *BlaziumAPI_ReportInGameBug(const char *message, const char *version, const char *os, const char *arch, const char *log, const char *build, const char *picture) {
	note("ReportInGameBug", picture);
	return getenv("STUB_REFUSE") ? "{\"ok\":true,\"bug_uid\":\"b1\",\"screenshot_missing\":\"the picture is outside the folders of the game\"}" : "{\"ok\":true,\"bug_uid\":\"b1\"}";
}

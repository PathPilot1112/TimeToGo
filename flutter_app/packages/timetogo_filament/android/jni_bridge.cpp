#include <android/native_window_jni.h>
#include <jni.h>

#include "../src/ffi_bridge.h"
#include "../src/filament_engine_core.hpp"

using timetogo::filament_core::FilamentEngineCore;

extern "C" {

JNIEXPORT jlong JNICALL
Java_com_timetogo_filament_TimetogoFilamentPlugin_nativeCreateEngine(
    JNIEnv* env,
    jobject /* thiz */,
    jobject surface,
    jint width,
    jint height,
    jint preferred_backend) {
  ANativeWindow* window = surface ? ANativeWindow_fromSurface(env, surface) : nullptr;
  void* handle = ttg_create_engine(
      static_cast<void*>(window),
      static_cast<uint32_t>(width),
      static_cast<uint32_t>(height),
      static_cast<int32_t>(preferred_backend));
  return reinterpret_cast<jlong>(handle);
}

JNIEXPORT void JNICALL
Java_com_timetogo_filament_TimetogoFilamentPlugin_nativeAttachSurface(
    JNIEnv* env,
    jobject /* thiz */,
    jlong handle_ptr,
    jobject surface,
    jint width,
    jint height) {
  if (handle_ptr == 0) return;
  auto* core = reinterpret_cast<FilamentEngineCore*>(handle_ptr);
  ANativeWindow* window = surface ? ANativeWindow_fromSurface(env, surface) : nullptr;
  core->attachWindow(
      static_cast<void*>(window),
      static_cast<uint32_t>(width),
      static_cast<uint32_t>(height));
}

JNIEXPORT void JNICALL
Java_com_timetogo_filament_TimetogoFilamentPlugin_nativeDetachSurface(
    JNIEnv* /* env */,
    jobject /* thiz */,
    jlong handle_ptr) {
  if (handle_ptr == 0) return;
  reinterpret_cast<FilamentEngineCore*>(handle_ptr)->detachWindow();
}

JNIEXPORT void JNICALL
Java_com_timetogo_filament_TimetogoFilamentPlugin_nativeResize(
    JNIEnv* /* env */,
    jobject /* thiz */,
    jlong handle_ptr,
    jint width,
    jint height) {
  if (handle_ptr == 0) return;
  ttg_resize_viewport(
      reinterpret_cast<void*>(handle_ptr),
      static_cast<uint32_t>(width),
      static_cast<uint32_t>(height));
}

JNIEXPORT void JNICALL
Java_com_timetogo_filament_TimetogoFilamentPlugin_nativePause(
    JNIEnv* /* env */,
    jobject /* thiz */,
    jlong handle_ptr) {
  if (handle_ptr == 0) return;
  ttg_pause_engine(reinterpret_cast<void*>(handle_ptr));
}

JNIEXPORT void JNICALL
Java_com_timetogo_filament_TimetogoFilamentPlugin_nativeResume(
    JNIEnv* /* env */,
    jobject /* thiz */,
    jlong handle_ptr) {
  if (handle_ptr == 0) return;
  ttg_resume_engine(reinterpret_cast<void*>(handle_ptr));
}

JNIEXPORT void JNICALL
Java_com_timetogo_filament_TimetogoFilamentPlugin_nativeDestroyEngine(
    JNIEnv* /* env */,
    jobject /* thiz */,
    jlong handle_ptr) {
  if (handle_ptr == 0) return;
  ttg_destroy_engine(reinterpret_cast<void*>(handle_ptr));
}

JNIEXPORT jstring JNICALL
Java_com_timetogo_filament_TimetogoFilamentPlugin_nativeLastError(
    JNIEnv* env,
    jobject /* thiz */,
    jlong handle_ptr) {
  if (handle_ptr == 0) return env->NewStringUTF("");
  char buf[512];
  ttg_copy_last_error(reinterpret_cast<void*>(handle_ptr), buf, sizeof(buf));
  return env->NewStringUTF(buf);
}

}  // extern "C"

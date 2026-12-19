#include "my_application.h"

int main(int argc, char** argv) {
  // Flutter's Wayland subsurface can stall at the initial window size
  // under Sway. Prefer XWayland there, keeping native Wayland as fallback.
  if (g_getenv("GDK_BACKEND") == nullptr && g_getenv("DISPLAY") != nullptr &&
      (g_getenv("SWAYSOCK") != nullptr ||
       g_strcmp0(g_getenv("XDG_CURRENT_DESKTOP"), "sway") == 0)) {
    gdk_set_allowed_backends("x11,wayland");
  }
  g_autoptr(MyApplication) app = my_application_new();
  return g_application_run(G_APPLICATION(app), argc, argv);
}

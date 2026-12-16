import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import QtQuick
import "../theme"

Scope {
    id: root

    IpcHandler {
        target: "notifications"

        function dismiss_all(): void {
            NotificationService.dismissAll();
        }

        function dnd_toggle(): void {
            Shared.set("dnd", !Shared.dnd);
        }
    }
}

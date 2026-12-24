pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "SystemLogic.js" as SystemLogic
import "DistroLogic.js" as DistroLogic

Singleton {
    id: root

    property string distro: ""
    property string compositor: ""
    property string kernel: ""
    property int packages: 0
    property real uptimeMs: 0

    property string osId: ""
    property string osIdLike: ""
    property string osPrettyName: ""
    property string osReleasePath: "/etc/os-release"

    readonly property string kernelText: SystemLogic.formatKernel(root.kernel)
    readonly property string shellText: SystemLogic.formatShell(Quickshell.env("SHELL"))
    readonly property string packagesText: SystemLogic.formatPackages(root.packages)
    readonly property string uptimeText: SystemLogic.formatUptime(root.uptimeMs)
    readonly property string distroGlyph: DistroLogic.distroGlyph(root.osId, root.osIdLike)

    FileView {
        id: idOsReleaseFile

        path: root.osReleasePath
        printErrors: false
        onLoaded: root.applyOsRelease(idOsReleaseFile.text())
        onLoadFailed: root.osReleasePath = "/usr/lib/os-release"
    }

    Process {
        id: idSystemInfoProcess

        command: ["fastfetch", "-s", "OS:WM:Kernel:Packages:Uptime", "--logo", "none", "--format", "json"]
        stdout: StdioCollector {
            id: idSystemInfoCollector

            onStreamFinished: root.applyFastfetch(idSystemInfoCollector.text)
        }
    }

    function refresh(): void {
        idSystemInfoProcess.running = true;
    }

    function applyOsRelease(text: string): void {
        const parsed = DistroLogic.parseOsRelease(text);
        root.osId = parsed.id;
        root.osIdLike = parsed.idLike.join(" ");
        root.osPrettyName = parsed.prettyName;
    }

    function applyFastfetch(text: string): void {
        const parsed = SystemLogic.parseFastfetch(text);
        root.distro = parsed.distro;
        root.compositor = parsed.compositor;
        root.kernel = parsed.kernel;
        root.packages = parsed.packages;
        root.uptimeMs = parsed.uptimeMs;
    }
}

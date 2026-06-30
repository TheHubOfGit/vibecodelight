import Foundation
import IOKit.hid
import VibeCodeLightCore

final class MotionControllerService: LightOutput {
    private enum Constants {
        static let vendorID = 0x054C
        static let productID = 0x03D5
    }

    private var manager: IOHIDManager?
    private var devices: [IOHIDDevice] = []
    private var reportDeduplicator = ReportDeduplicator()

    var deviceCount: Int {
        devices.count
    }

    init() {
        reconnect()
    }

    func reconnect() {
        close()
        reportDeduplicator.reset()

        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let matching: [String: Any] = [
            kIOHIDVendorIDKey: Constants.vendorID,
            kIOHIDProductIDKey: Constants.productID
        ]
        IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)
        IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))

        let deviceSet = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> ?? []
        devices = Array(deviceSet)
        for device in devices {
            IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        self.manager = manager
    }

    func write(report: [UInt8]) {
        guard !devices.isEmpty, let reportID = report.first else { return }
        guard reportDeduplicator.shouldWrite(report) else { return }
        for device in devices {
            report.withUnsafeBufferPointer { buffer in
                guard let baseAddress = buffer.baseAddress else { return }
                IOHIDDeviceSetReport(
                    device,
                    kIOHIDReportTypeOutput,
                    CFIndex(reportID),
                    baseAddress,
                    report.count
                )
            }
        }
    }

    func turnOff() {
        reportDeduplicator.reset()
        write(report: StatusReportBuilder.buildStatusReport(color: .off, rumble: 0))
        close()
    }

    private func close() {
        for device in devices {
            IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        if let manager {
            IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        devices.removeAll()
        manager = nil
    }
}

import SwiftUI
import AppKit

struct SettingsView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            statusRow

            if !state.accessibilityTrusted {
                accessibilityBanner
            }

            HStack {
                Text("Active").font(.body.weight(.medium))
                Spacer()
                Toggle("", isOn: $state.active)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }

            Divider()

            timeRow(label: "Start",
                    enabled: $state.startEnabled,
                    hour: $state.startHour,
                    minute: $state.startMinute)

            timeRow(label: "End",
                    enabled: $state.endEnabled,
                    hour: $state.endHour,
                    minute: $state.endMinute)

            daysSection

            Divider()

            HStack {
                Text("Launch at login")
                Spacer()
                Toggle("", isOn: $state.launchAtLogin)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }

            footer
        }
        .padding(14)
        .onAppear { state.refreshAccessibility() }
    }

    // MARK: - Subviews

    private var statusRow: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(state.isJiggling ? Color.green : Color.secondary.opacity(0.6))
                .frame(width: 8, height: 8)
            Text(state.statusText)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            if let at = state.lastJiggleAt {
                Text("Last move ") +
                Text(at, style: .relative).monospacedDigit() +
                Text(" ago")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private var accessibilityBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Accessibility permission required").font(.caption.weight(.semibold))
                Text("Needed to move the mouse.").font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Grant") { state.requestAccessibility() }
                .controlSize(.small)
        }
        .padding(8)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
    }

    private func timeRow(label: String,
                         enabled: Binding<Bool>,
                         hour: Binding<Int>,
                         minute: Binding<Int>) -> some View {
        HStack {
            Text(label)
            DatePicker("",
                       selection: hmBinding(hour: hour, minute: minute),
                       displayedComponents: .hourAndMinute)
                .labelsHidden()
                .datePickerStyle(.field)
                .disabled(!enabled.wrappedValue)
                .opacity(enabled.wrappedValue ? 1 : 0.45)
            Spacer()
            Toggle("", isOn: enabled)
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }

    private var daysSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Days")
                Spacer()
                Toggle("", isOn: $state.daysEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            HStack(spacing: 4) {
                ForEach(0..<7, id: \.self) { i in
                    dayPill(index: i)
                }
            }
            .disabled(!state.daysEnabled)
            .opacity(state.daysEnabled ? 1 : 0.45)
        }
    }

    private func dayPill(index i: Int) -> some View {
        let bit = 1 << i
        let selected = (state.daysMask & bit) != 0
        return Button {
            state.daysMask ^= bit
        } label: {
            Text(dayLetter(i))
                .font(.caption2.weight(.semibold))
                .frame(width: 26, height: 26)
                .background(selected ? Color.accentColor : Color.secondary.opacity(0.18))
                .foregroundStyle(selected ? Color.white : Color.primary)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private var footer: some View {
        HStack {
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.borderless)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Helpers

    private func dayLetter(_ i: Int) -> String {
        ["S", "M", "T", "W", "T", "F", "S"][i]
    }

    private func hmBinding(hour: Binding<Int>, minute: Binding<Int>) -> Binding<Date> {
        Binding<Date>(
            get: {
                var c = DateComponents()
                c.hour = hour.wrappedValue
                c.minute = minute.wrappedValue
                return Calendar.current.date(from: c) ?? Date()
            },
            set: { newDate in
                let c = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                hour.wrappedValue   = c.hour ?? 0
                minute.wrappedValue = c.minute ?? 0
            }
        )
    }
}

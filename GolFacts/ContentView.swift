// ContentView.swift
// Paste this into ContentView.swift ONLY. Keep GolfFactsApp.swift as the entry point.

import SwiftUI
import Combine

// ─────────────────────────────────────────
// MARK: – Constants
// ─────────────────────────────────────────

let sheetsAPIURL = "https://script.google.com/macros/s/AKfycbzbUJ0CJVl6yrq6ThBWN-cB3YL0o2xvrYoC-VVNXcjHm9AquQXNUn-EENBe9cokHU_V-A/exec"

let factIcons = ["⛳", "🏌️", "🌿", "🏆", "⛅", "🏅", "🌊", "🌄", "🎯", "🦅"]

// ─────────────────────────────────────────
// MARK: – Data Models
// ─────────────────────────────────────────

struct SheetFact: Codable {
    let golf_course: String
    let fact: String
}

struct SheetResponse: Codable {
    let data: [SheetFact]
}

struct FactEntry: Identifiable {
    let id = UUID()
    let course: String
    let text: String
    let icon: String
}

// ─────────────────────────────────────────
// MARK: – Google Sheets Fetch
// ─────────────────────────────────────────

func fetchAllFacts() async throws -> [SheetFact] {
    guard let url = URL(string: sheetsAPIURL) else { throw URLError(.badURL) }
    let (data, _) = try await URLSession.shared.data(from: url)
    let decoded = try JSONDecoder().decode(SheetResponse.self, from: data)
    return decoded.data
}

// ─────────────────────────────────────────
// MARK: – View Model
// ─────────────────────────────────────────

class GolfFactsViewModel: ObservableObject {
    @Published var currentCourse: String = ""
    @Published var currentFact: String = ""
    @Published var currentIcon: String = "⛳"
    @Published var isLoading = false
    @Published var errorMessage: String? = nil
    @Published var history: [FactEntry] = []
    @Published var isSaved = false

    // Countdown
    @Published var countdownDate: Date = Date()
    @Published var showDatePicker = false

    private var allFacts: [SheetFact] = []

    init() {
        // Load saved countdown date if one exists
        if let saved = UserDefaults.standard.object(forKey: "countdownDate") as? Date {
            countdownDate = saved
        } else {
            // Default to one year from now
            countdownDate = Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()
        }
        Task { await loadAndPickFact() }
    }

    // Fetch all facts then immediately pick one at random
    @MainActor
    func loadAndPickFact() async {
        isLoading = true
        errorMessage = nil
        do {
            allFacts = try await fetchAllFacts()
            pickRandomFact()
        } catch {
            errorMessage = "Couldn't load facts. Check your connection and try again."
        }
        isLoading = false
    }

    @MainActor
    func pickRandomFact() {
        guard !allFacts.isEmpty else { return }
        let picked = allFacts.randomElement()!
        let icon = factIcons.randomElement() ?? "⛳"
        currentCourse = picked.golf_course
        currentFact = picked.fact
        currentIcon = icon
        isSaved = false
        let entry = FactEntry(course: picked.golf_course, text: picked.fact, icon: icon)
        history.insert(entry, at: 0)
        if history.count > 5 { history.removeLast() }
    }

    @MainActor
    func saveFact() {
        isSaved = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            self.isSaved = false
        }
    }

    func saveCountdownDate() {
        UserDefaults.standard.set(countdownDate, forKey: "countdownDate")
    }

    var daysRemaining: Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let target = calendar.startOfDay(for: countdownDate)
        let components = calendar.dateComponents([.day], from: today, to: target)
        return max(0, components.day ?? 0)
    }

    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMMM d"
        return formatter.string(from: Date()).uppercased()
    }

    var countdownDateFormatted: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: countdownDate)
    }
}

// ─────────────────────────────────────────
// MARK: – Colors
// ─────────────────────────────────────────

extension Color {
    static let golfGreen      = Color(red: 0.494, green: 0.788, blue: 0.541)
    static let golfBackground = Color(red: 0.039, green: 0.102, blue: 0.055)
    static let golfCard       = Color(red: 0.102, green: 0.180, blue: 0.118)
    static let golfCardDark   = Color(red: 0.059, green: 0.122, blue: 0.071)
    static let golfCream      = Color(red: 0.941, green: 0.929, blue: 0.894)
}

// ─────────────────────────────────────────
// MARK: – Fact Card
// ─────────────────────────────────────────

struct FactCard: View {
    @ObservedObject var vm: GolfFactsViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {

            // Date label
            Text(vm.formattedDate)
                .font(.system(size: 11, weight: .medium))
                .tracking(1.5)
                .foregroundColor(Color.golfGreen)
                .padding(.bottom, 12)

            // Icon
            Text(vm.currentIcon)
                .font(.system(size: 34))
                .opacity(vm.isLoading ? 0.4 : 1.0)
                .animation(vm.isLoading
                    ? .easeInOut(duration: 0.6).repeatForever(autoreverses: true)
                    : .default, value: vm.isLoading)
                .padding(.bottom, 10)

            // Course name
            if vm.isLoading {
                Text("Finding your fact…")
                    .font(.system(size: 13, weight: .medium))
                    .tracking(1)
                    .foregroundColor(Color.golfGreen.opacity(0.5))
                    .italic()
                    .padding(.bottom, 8)
            } else if !vm.currentCourse.isEmpty {
                Text(vm.currentCourse.uppercased())
                    .font(.system(size: 12, weight: .semibold))
                    .tracking(2)
                    .foregroundColor(Color.golfGreen)
                    .padding(.bottom, 8)
            }

            // Fact text
            if vm.isLoading {
                Rectangle()
                    .fill(Color.white.opacity(0.06))
                    .frame(height: 80)
                    .cornerRadius(8)
            } else if let err = vm.errorMessage {
                Text(err)
                    .font(.custom("Georgia", size: 16))
                    .foregroundColor(Color.golfCream.opacity(0.4))
                    .italic()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: 80, alignment: .topLeading)
            } else {
                Text(vm.currentFact)
                    .font(.custom("Georgia", size: 17))
                    .lineSpacing(6)
                    .foregroundColor(Color.golfCream)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: 80, alignment: .topLeading)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Color.golfCard, Color.golfCardDark],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.golfGreen.opacity(0.2), lineWidth: 1))
        .cornerRadius(24)
    }
}

// ─────────────────────────────────────────
// MARK: – Countdown Banner
// ─────────────────────────────────────────

struct CountdownBanner: View {
    @ObservedObject var vm: GolfFactsViewModel

    var body: some View {
        VStack(spacing: 10) {
            // Countdown display
            VStack(spacing: 4) {
                Text("\(vm.daysRemaining)")
                    .font(.custom("Georgia-Bold", size: 52))
                    .foregroundColor(Color.golfGreen)
                    .lineLimit(1)

                Text("days left 'til the golf comes home!")
                    .font(.system(size: 13, weight: .medium))
                    .tracking(0.5)
                    .foregroundColor(Color.golfCream.opacity(0.6))
                    .multilineTextAlignment(.center)

                Text("Target: \(vm.countdownDateFormatted)")
                    .font(.system(size: 11))
                    .foregroundColor(Color.golfGreen.opacity(0.5))
                    .padding(.top, 2)
            }

            // Set date button
            Button(action: { vm.showDatePicker.toggle() }) {
                Text(vm.showDatePicker ? "Done" : "✎  Set Date")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Color.golfGreen.opacity(0.7))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.golfGreen.opacity(0.1))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.golfGreen.opacity(0.25), lineWidth: 1)
                    )
                    .cornerRadius(10)
            }
            .buttonStyle(.plain)

            // Inline date picker
            if vm.showDatePicker {
                DatePicker(
                    "",
                    selection: $vm.countdownDate,
                    in: Date()...,
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .colorScheme(.dark)
                .accentColor(Color.golfGreen)
                .onChange(of: vm.countdownDate) { _ in
                    vm.saveCountdownDate()
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(Color.golfCard.opacity(0.6))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.golfGreen.opacity(0.15), lineWidth: 1))
        .cornerRadius(20)
    }
}

// ─────────────────────────────────────────
// MARK: – History Row
// ─────────────────────────────────────────

struct HistoryRow: View {
    let entry: FactEntry

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(Color.golfGreen.opacity(0.45))
                .frame(width: 8, height: 8)
                .padding(.top, 5)

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.course.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.5)
                    .foregroundColor(Color.golfGreen.opacity(0.7))

                Text(entry.text.count > 90 ? String(entry.text.prefix(90)) + "…" : entry.text)
                    .font(.system(size: 13))
                    .foregroundColor(Color.golfCream.opacity(0.5))
                    .lineSpacing(4)
            }
        }
        .padding(.vertical, 12)
    }
}

// ─────────────────────────────────────────
// MARK: – Content View
// ─────────────────────────────────────────

struct ContentView: View {
    @StateObject private var vm = GolfFactsViewModel()

    var body: some View {
        ZStack {
            Color.golfBackground.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {

                    // ── Header ───────────────────────────────
                    VStack(alignment: .leading, spacing: 4) {
                        Text("TODAY'S ROUND")
                            .font(.system(size: 11, weight: .medium))
                            .tracking(2)
                            .foregroundColor(Color.golfGreen)
                        Text("Golf Facts")
                            .font(.custom("Georgia-Bold", size: 28))
                            .foregroundColor(Color.golfCream)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    .padding(.bottom, 16)

                    // ── Fact Card ────────────────────────────
                    FactCard(vm: vm)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 14)

                    // ── Action Buttons ───────────────────────
                    HStack(spacing: 10) {
                        Button(action: { vm.pickRandomFact() }) {
                            HStack {
                                if vm.isLoading {
                                    ProgressView()
                                        .progressViewStyle(CircularProgressViewStyle(tint: Color.golfBackground))
                                        .scaleEffect(0.8)
                                }
                                Text(vm.isLoading ? "Loading…" : "New Fact")
                                    .font(.system(size: 14, weight: .medium))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(vm.isLoading ? Color.golfGreen.opacity(0.45) : Color.golfGreen)
                            .foregroundColor(Color.golfBackground)
                            .cornerRadius(14)
                        }
                        .disabled(vm.isLoading || vm.currentFact.isEmpty)

                        Button(action: vm.saveFact) {
                            Text(vm.isSaved ? "♥" : "♡")
                                .font(.system(size: 18))
                                .foregroundColor(vm.isSaved
                                    ? Color(red: 0.91, green: 0.44, blue: 0.44)
                                    : Color.white.opacity(0.6))
                                .frame(width: 50, height: 50)
                                .background(Color.white.opacity(0.06))
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.1), lineWidth: 1))
                                .cornerRadius(14)
                        }
                        .buttonStyle(.plain)

                        Button(action: { Task { await vm.loadAndPickFact() } }) {
                            Text("↻")
                                .font(.system(size: 18))
                                .foregroundColor(Color.golfGreen.opacity(0.7))
                                .frame(width: 50, height: 50)
                                .background(Color.golfGreen.opacity(0.08))
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.golfGreen.opacity(0.2), lineWidth: 1))
                                .cornerRadius(14)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)

                    // ── History ──────────────────────────────
                    VStack(alignment: .leading, spacing: 0) {
                        Text("RECENT FACTS")
                            .font(.system(size: 11, weight: .medium))
                            .tracking(2)
                            .foregroundColor(Color.white.opacity(0.28))
                            .padding(.bottom, 10)

                        if vm.history.isEmpty {
                            Text("No facts yet — loading…")
                                .font(.system(size: 13))
                                .foregroundColor(Color.white.opacity(0.2))
                                .padding(.vertical, 8)
                        } else {
                            ForEach(vm.history) { entry in
                                HistoryRow(entry: entry)
                                if entry.id != vm.history.last?.id {
                                    Divider().background(Color.white.opacity(0.06))
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)

                    // ── Countdown Banner ─────────────────────
                    CountdownBanner(vm: vm)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 40)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

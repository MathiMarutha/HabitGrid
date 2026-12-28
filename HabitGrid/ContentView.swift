import SwiftUI

// MARK: - Model
struct Habit: Identifiable, Codable {
    var id = UUID()
    var name: String
    var icon: String
    var colorHex: String
    var completedDates: [String] // Format: "yyyy-MM-dd"
    
    var color: Color {
        Color(hex: colorHex)
    }
    
    func isCompleted(on date: Date) -> Bool {
        completedDates.contains(date.formattedKey)
    }
    
    mutating func toggle(date: Date) {
        let key = date.formattedKey
        if let index = completedDates.firstIndex(of: key) {
            completedDates.remove(at: index)
        } else {
            completedDates.append(key)
        }
    }
    
    var currentStreak: Int {
        var streak = 0
        var checkDate = Calendar.current.startOfDay(for: Date())
        let todayKey = checkDate.formattedKey
        
        if !completedDates.contains(todayKey) {
            guard let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: checkDate) else { return 0 }
            checkDate = yesterday
        }
        
        while completedDates.contains(checkDate.formattedKey) {
            streak += 1
            guard let prev = Calendar.current.date(byAdding: .day, value: -1, to: checkDate) else { break }
            checkDate = prev
        }
        return streak
    }
}

// MARK: - Helpers
extension Date {
    var formattedKey: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: self)
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8) & 0xFF) / 255
        let b = Double(int & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

// MARK: - Main View
struct ContentView: View {
    @State private var habits: [Habit] = []
    @State private var showAddSheet = false
    
    private let saveKey = "SavedHabits_V1"
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(hex: "0D0D0F").ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 16) {
                        if habits.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "square.grid.3x3.fill")
                                    .font(.system(size: 48))
                                    .foregroundStyle(.gray.opacity(0.5))
                                Text("No habits yet")
                                    .font(.headline)
                                    .foregroundStyle(.gray)
                                Text("Tap + to create your first habit grid.")
                                    .font(.subheadline)
                                    .foregroundStyle(.gray.opacity(0.7))
                            }
                            .padding(.top, 100)
                        } else {
                            ForEach($habits) { $habit in
                                HabitCardView(habit: $habit, onDelete: {
                                    deleteHabit(habit)
                                })
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("HabitGrid")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddSheet = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.white)
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) {
                AddHabitView { newHabit in
                    habits.append(newHabit)
                    saveHabits()
                }
            }
            .onAppear(perform: loadHabits)
            .onChange(of: habits.map { $0.completedDates.count }) { _, _ in
                saveHabits()
            }
        }
    }
    
    private func deleteHabit(_ habit: Habit) {
        habits.removeAll { $0.id == habit.id }
        saveHabits()
    }
    
    private func saveHabits() {
        if let data = try? JSONEncoder().encode(habits) {
            UserDefaults.standard.set(data, forKey: saveKey)
        }
    }
    
    private func loadHabits() {
        if let data = UserDefaults.standard.data(forKey: saveKey),
           let decoded = try? JSONDecoder().decode([Habit].self, from: data) {
            habits = decoded
        } else {
            // Default sample habits on first launch
            habits = [
                Habit(name: "Morning Run", icon: "figure.run", colorHex: "30D158", completedDates: [Date().formattedKey]),
                Habit(name: "Read 20 Mins", icon: "book.fill", colorHex: "0A84FF", completedDates: []),
                Habit(name: "Drink Water", icon: "drop.fill", colorHex: "64D2FF", completedDates: [])
            ]
            saveHabits()
        }
    }
}

// MARK: - HabitKit-Style Card View
struct HabitCardView: View {
    @Binding var habit: Habit
    var onDelete: () -> Void
    
    private let columns = 18
    private let rows = 5
    
    private var datesGrid: [Date] {
        let totalDays = columns * rows
        let today = Calendar.current.startOfDay(for: Date())
        return (0..<totalDays).reversed().compactMap {
            Calendar.current.date(byAdding: .day, value: -$0, to: today)
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(habit.color.opacity(0.2))
                        .frame(width: 40, height: 40)
                    Image(systemName: habit.icon)
                        .foregroundStyle(habit.color)
                        .font(.system(size: 18, weight: .semibold))
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(habit.name)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("\(habit.currentStreak) day streak")
                        .font(.caption)
                        .foregroundStyle(.gray)
                }
                
                Spacer()
                
                // Today Check-in Button
                Button {
                    withAnimation(.spring(response: 0.25)) {
                        habit.toggle(date: Date())
                    }
                } label: {
                    Image(systemName: habit.isCompleted(on: Date()) ? "checkmark.square.fill" : "plus.square.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(habit.isCompleted(on: Date()) ? habit.color : .gray.opacity(0.4))
                }
            }
            
            // Heatmap Contribution Grid
            let gridRows = Array(repeating: GridItem(.fixed(12), spacing: 4), count: rows)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHGrid(rows: gridRows, spacing: 4) {
                    ForEach(datesGrid, id: \.self) { date in
                        let done = habit.isCompleted(on: date)
                        RoundedRectangle(cornerRadius: 3)
                            .fill(done ? habit.color : habit.color.opacity(0.12))
                            .frame(width: 12, height: 12)
                            .onTapGesture {
                                withAnimation(.easeInOut(duration: 0.15)) {
                                    habit.toggle(date: date)
                                }
                            }
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(16)
        .background(Color(hex: "1C1C1E"))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .contextMenu {
            Button(role: .destructive, action: onDelete) {
                Label("Delete Habit", systemImage: "trash")
            }
        }
    }
}

// MARK: - Add Habit Sheet
struct AddHabitView: View {
    @Environment(\.dismiss) var dismiss
    var onSave: (Habit) -> Void
    
    @State private var name = ""
    @State private var selectedIcon = "flame.fill"
    @State private var selectedColor = "30D158"
    
    private let icons = ["flame.fill", "figure.run", "book.fill", "drop.fill", "dumbbell.fill", "bed.double.fill", "brain.head.profile", "heart.fill"]
    private let colors = ["30D158", "0A84FF", "FF453A", "FF9F0A", "BF5AF2", "64D2FF", "FFD60A"]
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Habit Name") {
                    TextField("e.g., Walk 10k steps", text: $name)
                }
                
                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                        ForEach(icons, id: \.self) { icon in
                            Image(systemName: icon)
                                .font(.title2)
                                .frame(width: 44, height: 44)
                                .background(selectedIcon == icon ? Color(hex: selectedColor).opacity(0.25) : Color.clear)
                                .foregroundStyle(selectedIcon == icon ? Color(hex: selectedColor) : .gray)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                .onTapGesture { selectedIcon = icon }
                        }
                    }
                    .padding(.vertical, 4)
                }
                
                Section("Color") {
                    HStack(spacing: 12) {
                        ForEach(colors, id: \.self) { hex in
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 30, height: 30)
                                .overlay(
                                    Circle().stroke(.white, lineWidth: selectedColor == hex ? 2.5 : 0)
                                )
                                .onTapGesture { selectedColor = hex }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("New Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let newHabit = Habit(name: name, icon: selectedIcon, colorHex: selectedColor, completedDates: [])
                        onSave(newHabit)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
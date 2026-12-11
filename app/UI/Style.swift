import SwiftUI

extension Color {
    static let brand = Color(red: 0.18, green: 0.36, blue: 0.83)
    static let navy = Color(red: 0.08, green: 0.15, blue: 0.29)
    static let paper = Color(uiColor: .systemGroupedBackground)
    static let tile = Color(uiColor: .secondarySystemGroupedBackground)
    static let pine = Color(red: 0.02, green: 0.52, blue: 0.40)
    static let amber = Color(red: 0.77, green: 0.41, blue: 0.04)
    static let coral = Color(red: 0.83, green: 0.24, blue: 0.29)
    static func mark(_ grade: Int?) -> Color {
        switch grade {
        case 5: return .pine
        case 4: return .brand
        case 3: return .amber
        case 1, 2: return .coral
        default: return .secondary
        }
    }
}

func decimal(_ value: Double?) -> String {
    guard let value else { return "—" }
    return String(format: "%.2f", locale: Locale(identifier: "ru_RU"), value)
}

extension Status {
    var color: Color {
        switch self {
        case .present: return .pine
        case .late: return .amber
        case .duty: return .brand
        case .absent, .ill: return .coral
        case .unmarked: return .secondary
        }
    }
    var symbol: String {
        switch self {
        case .present: return "checkmark.circle.fill"
        case .late: return "clock.fill"
        case .duty: return "person.badge.clock.fill"
        case .ill: return "cross.case.fill"
        case .absent: return "minus.circle.fill"
        case .unmarked: return "questionmark.circle"
        }
    }
}

extension View {
    func panel(_ inset: CGFloat = 16) -> some View {
        padding(inset).background(Color.tile, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
    }

    func page() -> some View {
        frame(maxWidth: 600).padding(.horizontal, 18).padding(.vertical, 12)
            .frame(maxWidth: .infinity)
    }

    func primaryAction() -> some View {
        font(.headline).frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(.white).background(Color.brand, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct Badge: View {
    let symbol: String
    var color: Color = .brand
    var body: some View {
        Image(systemName: symbol).font(.title3.weight(.semibold))
            .foregroundStyle(color).frame(width: 44, height: 44)
            .background(color.opacity(0.11), in: RoundedRectangle(cornerRadius: 13))
            .accessibilityHidden(true)
    }
}

struct Metric: View {
    let value: String
    let label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.system(.title2, design: .rounded, weight: .bold)).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
    }
}

struct SectionHeading: View {
    let text: String
    var hint: String = ""
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text).font(.headline)
            Spacer()
            Text(hint).foregroundStyle(.secondary).font(.subheadline)
        }.padding(.horizontal, 3)
    }
}

struct GradeBadge: View {
    let grade: Int?
    var empty = "—"
    var body: some View {
        Text(grade.map(String.init) ?? empty)
            .font(.system(.headline, design: .rounded, weight: .bold))
            .frame(minWidth: 36, minHeight: 36)
            .foregroundStyle(Color.mark(grade))
            .background(Color.mark(grade).opacity(0.11), in: RoundedRectangle(cornerRadius: 11))
    }
}

struct StatusText: View {
    let status: Status
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: status.symbol).accessibilityHidden(true)
            Text(status.label)
        }.font(.caption.weight(.medium)).foregroundStyle(status.color)
    }
}

struct SubjectMenu: View {
    @Binding var subject: Subject
    var body: some View {
        Menu {
            Picker("Дисциплина", selection: $subject) {
                ForEach(Subject.allCases) { Text($0.rawValue).tag($0) }
            }
        } label: {
            HStack(spacing: 8) {
                Text(subject.rawValue).font(.title3.bold())
                Image(systemName: "chevron.down").font(.caption.bold()).foregroundStyle(Color.brand)
            }.foregroundStyle(.primary).frame(minHeight: 44)
        }.accessibilityIdentifier("subject")
    }
}

struct DayPicker: View {
    @Binding var day: LessonDay
    var body: some View {
        HStack(spacing: 5) {
            ForEach(LessonDay.allCases) { option in
                Button {
                    day = option
                } label: {
                    Text(option.short).font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(day == option ? Color.white : Color.secondary)
                        .background(day == option ? Color.brand : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 12))
                }.accessibilityAddTraits(day == option ? .isSelected : [])
                    .accessibilityIdentifier("day-\(option.index)")
            }
        }.padding(4).background(Color.tile, in: RoundedRectangle(cornerRadius: 16))
    }
}

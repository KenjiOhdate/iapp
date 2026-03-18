import SwiftUI

// MARK: - ContentView
struct ContentView: View {

    @StateObject private var game = GameModel(size: 10, mineCount: 20)

    /// false = 掘るモード（タップで開く）
    /// true  = 旗モード（タップで旗を立てる/外す）
    @State private var isFlagMode = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {

                // ── ステータスバー ──────────────────────
                HStack {
                    // 残り地雷数
                    HStack(spacing: 4) {
                        Image(systemName: "flag.fill")
                            .foregroundColor(.red)
                        Text(String(format: "%03d", max(game.remainingMines, 0)))
                            .font(.system(size: 22, weight: .bold, design: .monospaced))
                            .foregroundColor(.red)
                    }
                    .frame(minWidth: 80, alignment: .leading)

                    Spacer()

                    // リセットボタン（タップで新しいゲーム）
                    Button(action: {
                        game.resetGame()
                        isFlagMode = false          // モードもリセット
                    }) {
                        Text(faceEmoji)
                            .font(.system(size: 32))
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    // タイマー
                    HStack(spacing: 4) {
                        Text(String(format: "%03d", game.elapsedTime))
                            .font(.system(size: 22, weight: .bold, design: .monospaced))
                            .foregroundColor(.blue)
                        Image(systemName: "timer")
                            .foregroundColor(.blue)
                    }
                    .frame(minWidth: 80, alignment: .trailing)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .background(Color(UIColor.systemGray5))
                .cornerRadius(10)
                .padding(.horizontal)

                // ── モード切替ボタン ───────────────────
                ModeToggleButton(isFlagMode: $isFlagMode)
                    .disabled(game.gameState == .won || game.gameState == .lost)

                // ── ゲームボード ───────────────────────
                BoardView(game: game, isFlagMode: isFlagMode)

                // ── 状態メッセージ ─────────────────────
                switch game.gameState {
                case .won:
                    Text("🎉 クリア！  Time: \(game.elapsedTime)秒")
                        .font(.headline)
                        .foregroundColor(.green)
                        .padding(.top, 4)
                case .lost:
                    Text("💥 ゲームオーバー — 😊 をタップしてリセット")
                        .font(.headline)
                        .foregroundColor(.red)
                        .padding(.top, 4)
                default:
                    EmptyView()
                }

                Spacer()
            }
            .padding(.top, 8)
            .navigationTitle("マインスイーパー")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var faceEmoji: String {
        switch game.gameState {
        case .won:  return "😎"
        case .lost: return "😵"
        default:    return "🙂"
        }
    }
}

// MARK: - ModeToggleButton
struct ModeToggleButton: View {
    @Binding var isFlagMode: Bool

    var body: some View {
        Button(action: { isFlagMode.toggle() }) {
            HStack(spacing: 12) {
                // 掘るモード側
                modeLabel(
                    icon:    "⛏",
                    label:   "掘る",
                    active:  !isFlagMode,
                    activeColor: Color(UIColor.systemGray2)
                )

                // 区切り
                Text("/")
                    .foregroundColor(.secondary)
                    .font(.headline)

                // 旗モード側
                modeLabel(
                    icon:    "🚩",
                    label:   "旗",
                    active:  isFlagMode,
                    activeColor: Color.orange.opacity(0.85)
                )
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isFlagMode ? Color.orange.opacity(0.15) : Color(UIColor.systemGray6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isFlagMode ? Color.orange : Color(UIColor.systemGray3), lineWidth: 1.5)
                    )
            )
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.2), value: isFlagMode)
    }

    @ViewBuilder
    private func modeLabel(icon: String, label: String, active: Bool, activeColor: Color) -> some View {
        HStack(spacing: 6) {
            Text(icon).font(.system(size: 20))
            Text(label)
                .font(.system(size: 15, weight: active ? .bold : .regular))
                .foregroundColor(active ? .primary : .secondary)
        }
        .scaleEffect(active ? 1.08 : 0.92)
        .animation(.easeInOut(duration: 0.15), value: active)
    }
}

// MARK: - BoardView
struct BoardView: View {
    @ObservedObject var game: GameModel
    let isFlagMode: Bool

    var cellSize: CGFloat {
        let screenWidth = UIScreen.main.bounds.width
        let spacing = CGFloat(game.size - 1) * 2
        let padding: CGFloat = 24
        return floor((screenWidth - padding - spacing) / CGFloat(game.size))
    }

    var body: some View {
        let cols = Array(repeating: GridItem(.fixed(cellSize), spacing: 2), count: game.size)

        LazyVGrid(columns: cols, spacing: 2) {
            ForEach(0..<game.size * game.size, id: \.self) { index in
                CellView(
                    cell:       game.cells[index],
                    index:      index,
                    game:       game,
                    isFlagMode: isFlagMode
                )
            }
        }
        .padding(6)
        .background(Color(UIColor.systemGray4))
        .cornerRadius(8)
        // 旗モード中はボードにうっすらオレンジの枠
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isFlagMode ? Color.orange.opacity(0.5) : Color.clear, lineWidth: 2)
        )
        .padding(.horizontal, 10)
        .animation(.easeInOut(duration: 0.2), value: isFlagMode)
    }
}

// MARK: - CellView
struct CellView: View {
    let cell:       Cell
    let index:      Int
    @ObservedObject var game: GameModel
    let isFlagMode: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(backgroundColor)
            cellContent
        }
        .frame(width: boardCellSize, height: boardCellSize)
        // ── タップ1つで動作が確定（長押し不要）──
        .onTapGesture {
            guard !cell.isRevealed else { return }
            if isFlagMode {
                game.toggleFlag(at: index)      // 旗モード: フラグ操作
            } else {
                game.reveal(at: index)           // 掘るモード: セルを開く
            }
        }
        .allowsHitTesting(game.gameState != .won && game.gameState != .lost)
    }

    private var boardCellSize: CGFloat {
        let screenWidth = UIScreen.main.bounds.width
        let spacing = CGFloat(game.size - 1) * 2
        let padding: CGFloat = 24
        return floor((screenWidth - padding - spacing) / CGFloat(game.size))
    }

    private var backgroundColor: Color {
        if cell.isRevealed {
            return cell.isMine ? Color.red.opacity(0.35) : Color(UIColor.systemGray6)
        } else if isFlagMode && !cell.isFlagged {
            // 旗モード時: 未開封セルをわずかにオレンジ色に
            return Color(UIColor.systemGray3).opacity(0.85)
        } else {
            return Color(UIColor.systemGray3)
        }
    }

    @ViewBuilder
    private var cellContent: some View {
        if cell.isRevealed {
            if cell.isMine {
                Text("💣").font(.system(size: boardCellSize * 0.55))
            } else if cell.adjacentMines > 0 {
                Text("\(cell.adjacentMines)")
                    .font(.system(size: boardCellSize * 0.5, weight: .bold))
                    .foregroundColor(numberColor(cell.adjacentMines))
            }
        } else if cell.isFlagged {
            Text("🚩").font(.system(size: boardCellSize * 0.55))
        }
    }

    private func numberColor(_ n: Int) -> Color {
        switch n {
        case 1: return Color(red: 0,   green: 0,   blue: 1)
        case 2: return Color(red: 0,   green: 0.5, blue: 0)
        case 3: return Color(red: 1,   green: 0,   blue: 0)
        case 4: return Color(red: 0,   green: 0,   blue: 0.5)
        case 5: return Color(red: 0.5, green: 0,   blue: 0)
        case 6: return Color(red: 0,   green: 0.5, blue: 0.5)
        case 7: return Color(red: 0.5, green: 0,   blue: 0.5)
        case 8: return Color(UIColor.darkGray)
        default: return .primary
        }
    }
}

// MARK: - Preview
#Preview {
    ContentView()
}

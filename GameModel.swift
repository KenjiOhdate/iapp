import Foundation
import Combine

// MARK: - Cell（struct に変更 → SwiftUI が変更を検知できる）
struct Cell {
    var isRevealed: Bool = false
    var isFlagged:  Bool = false
    var isMine:     Bool = false
    var adjacentMines: Int = 0
}

// MARK: - ゲーム状態
enum GameState {
    case idle       // 未開始
    case playing    // プレイ中
    case won        // クリア
    case lost       // ゲームオーバー
}

// MARK: - GameModel
class GameModel: ObservableObject {

    let size:      Int
    let mineCount: Int

    @Published var cells:       [Cell]     = []
    @Published var gameState:   GameState  = .idle
    @Published var elapsedTime: Int        = 0
    @Published var flagCount:   Int        = 0

    // タイマー
    private var timerCancellable: AnyCancellable?

    // 残り地雷表示用
    var remainingMines: Int { mineCount - flagCount }

    // MARK: Init
    init(size: Int = 10, mineCount: Int = 20) {
        self.size      = size
        self.mineCount = mineCount
        resetGame()
    }

    // MARK: リセット
    func resetGame() {
        timerCancellable?.cancel()
        elapsedTime = 0
        flagCount   = 0
        gameState   = .idle
        cells       = Array(repeating: Cell(), count: size * size)
        placeMines()
        calculateAdjacents()
    }

    // MARK: 地雷配置
    private func placeMines() {
        var positions = Array(0..<(size * size)).shuffled()
        for i in 0..<mineCount {
            cells[positions[i]].isMine = true
        }
    }

    // MARK: 隣接地雷数計算（端をまたぐバグを修正）
    private func calculateAdjacents() {
        for i in 0..<cells.count {
            guard !cells[i].isMine else { continue }
            cells[i].adjacentMines = neighbors(of: i).filter { cells[$0].isMine }.count
        }
    }

    // 隣接インデックスを行・列で正確に取得
    func neighbors(of index: Int) -> [Int] {
        let row = index / size
        let col = index % size
        var result: [Int] = []
        for dr in -1...1 {
            for dc in -1...1 {
                guard !(dr == 0 && dc == 0) else { continue }
                let nr = row + dr
                let nc = col + dc
                guard nr >= 0 && nr < size && nc >= 0 && nc < size else { continue }
                result.append(nr * size + nc)
            }
        }
        return result
    }

    // MARK: タイマー開始
    private func startTimer() {
        timerCancellable = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self, self.gameState == .playing else { return }
                self.elapsedTime = min(self.elapsedTime + 1, 999)
            }
    }

    // MARK: セル開く
    func reveal(at index: Int) {
        guard gameState != .won && gameState != .lost else { return }
        guard !cells[index].isRevealed && !cells[index].isFlagged else { return }

        // 最初のタップでタイマー開始
        if gameState == .idle {
            gameState = .playing
            startTimer()
        }

        revealCell(at: index)
        checkWin()
    }

    private func revealCell(at index: Int) {
        guard !cells[index].isRevealed && !cells[index].isFlagged else { return }
        cells[index].isRevealed = true

        if cells[index].isMine {
            // ゲームオーバー：全地雷を開示
            gameState = .lost
            timerCancellable?.cancel()
            for i in 0..<cells.count where cells[i].isMine {
                cells[i].isRevealed = true
            }
            return
        }

        // 周囲に地雷がなければ再帰的に開く（フラッドフィル）
        if cells[index].adjacentMines == 0 {
            for neighbor in neighbors(of: index) {
                revealCell(at: neighbor)
            }
        }
    }

    // MARK: フラグ
    func toggleFlag(at index: Int) {
        guard gameState == .idle || gameState == .playing else { return }
        guard !cells[index].isRevealed else { return }

        if cells[index].isFlagged {
            cells[index].isFlagged = false
            flagCount -= 1
        } else {
            cells[index].isFlagged = true
            flagCount += 1
        }
    }

    // MARK: 勝利判定
    private func checkWin() {
        // 地雷以外の全セルが開いていればクリア
        let unrevealedSafe = cells.filter { !$0.isRevealed && !$0.isMine }
        guard unrevealedSafe.isEmpty else { return }

        gameState = .won
        timerCancellable?.cancel()
        // 残りの地雷セルに自動でフラグを立てる
        for i in 0..<cells.count where cells[i].isMine && !cells[i].isFlagged {
            cells[i].isFlagged = true
            flagCount += 1
        }
    }
}

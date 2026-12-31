//
//  LedgerDatasetChecksumTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import Testing

/// 以 SwiftData 帳本重算每個黃金向量，確認和共用模組算出相同的序列化與 checksum
///
/// - Note: 環境變數 `BL_RECORD_PARITY_FIXTURES` 為 `1` 時先重寫黃金向量再比對，平常與 CI 不寫檔
struct LedgerDatasetChecksumTests {

    // MARK: - Properties

    /// repo 內的黃金向量目錄
    private let library = ParityFixtureLibrary(
        directory: TestPaths().iosRoot
            .appending(path: "../../shared/fixtures/dataset")
            .standardized,
        isRecording: ProcessInfo.processInfo.environment["BL_RECORD_PARITY_FIXTURES"] == "1"
    )

    // spectra-scenario: ledger-dataset-checksum / The Swift implementation
    // spectra-scenario: ledger-dataset-checksum / A vector containing non-ASCII text
    // spectra-scenario: ledger-dataset-checksum / Records are stored in a different physical order
    // spectra-scenario: ledger-dataset-checksum / A note with a tab and a slash
    /// 驗證每個黃金向量的序列化、checksum、逐筆雜湊與金額合計都和檔案相同
    @Test
    func check_datasetChecksum_和黃金向量相同() async {
        // Given
        let subject = DatasetChecksumParity()
        var mismatch: ParityFixtureError?

        // When
        do throws(ParityFixtureError) {
            try await library.check(subject)
        } catch {
            mismatch = error
        }

        // Then
        #expect(mismatch == nil)
    }
}

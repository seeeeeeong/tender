package dev.seeeeeeong.tender

import com.google.mlkit.common.MlKitException

sealed interface ScannerProblem {
    data object StillDownloading : ScannerProblem

    data class Failed(val reason: String) : ScannerProblem

    companion object {
        fun of(errorCode: Int?, reason: String): ScannerProblem =
            if (errorCode == MlKitException.CODE_SCANNER_UNAVAILABLE) StillDownloading else Failed(reason)
    }
}

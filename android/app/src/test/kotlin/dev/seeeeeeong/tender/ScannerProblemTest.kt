package dev.seeeeeeong.tender

import com.google.mlkit.common.MlKitException
import kotlin.test.Test
import kotlin.test.assertEquals

class ScannerProblemTest {
    @Test
    fun isStillDownloadingWhenPlayServicesHasNoScannerYet() {
        val problem = ScannerProblem.of(MlKitException.CODE_SCANNER_UNAVAILABLE, "Waiting for the Barcode UI module to be downloaded.")

        assertEquals(ScannerProblem.StillDownloading, problem)
    }

    @Test
    fun keepsTheReasonOfAnyOtherProblem() {
        val problem = ScannerProblem.of(MlKitException.CODE_SCANNER_GOOGLE_PLAY_SERVICES_VERSION_TOO_OLD, "please upgrade")

        assertEquals(ScannerProblem.Failed("please upgrade"), problem)
    }

    @Test
    fun keepsTheReasonOfAProblemWithoutACode() {
        assertEquals(ScannerProblem.Failed("no Play services"), ScannerProblem.of(null, "no Play services"))
    }
}

package dev.seeeeeeong.tender

import android.app.Activity
import com.google.android.gms.common.moduleinstall.ModuleInstall
import com.google.android.gms.common.moduleinstall.ModuleInstallRequest
import com.google.mlkit.common.MlKitException
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.codescanner.GmsBarcodeScanner
import com.google.mlkit.vision.codescanner.GmsBarcodeScannerOptions
import com.google.mlkit.vision.codescanner.GmsBarcodeScanning

class PairingScanner(private val activity: Activity) {
    fun prepare() {
        ModuleInstall.getClient(activity)
            .installModules(ModuleInstallRequest.newBuilder().addApi(qrScanner()).build())
    }

    fun scan(onScanned: (String) -> Unit, onProblem: (ScannerProblem) -> Unit) {
        qrScanner()
            .startScan()
            .addOnSuccessListener { barcode -> barcode.rawValue?.let(onScanned) }
            .addOnFailureListener { error -> onProblem(problemOf(error)) }
    }

    private fun qrScanner(): GmsBarcodeScanner {
        val options = GmsBarcodeScannerOptions.Builder()
            .setBarcodeFormats(Barcode.FORMAT_QR_CODE)
            .build()
        return GmsBarcodeScanning.getClient(activity, options)
    }

    private fun problemOf(error: Exception): ScannerProblem =
        ScannerProblem.of((error as? MlKitException)?.errorCode, error.localizedMessage ?: error.javaClass.simpleName)
}

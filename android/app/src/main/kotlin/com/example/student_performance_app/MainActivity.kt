package com.example.student_performance_app

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.print.PrintAttributes
import android.print.PrintManager
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private var csvReply: MethodChannel.Result? = null
    private val printViews = mutableListOf<WebView>()

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "student_performance/documents")
            .setMethodCallHandler { call, reply ->
                when (call.method) {
                    "csv" -> {
                        if (csvReply != null) {
                            reply.error("busy", "A file picker is already open.", null)
                        } else {
                            csvReply = reply
                            try {
                                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                                    .addCategory(Intent.CATEGORY_OPENABLE).setType("*/*")
                                startActivityForResult(intent, 801)
                            } catch (e: Exception) {
                                csvReply = null
                                reply.error("picker", e.message, null)
                            }
                        }
                    }
                    "print" -> {
                        val title = call.argument<String>("title")!!
                        val html = call.argument<String>("html")!!
                        val view = WebView(this)
                        printViews.add(view)
                        view.webViewClient = object : WebViewClient() {
                            override fun onPageFinished(v: WebView, url: String) {
                                v.webViewClient = WebViewClient()
                                try {
                                    val manager = getSystemService(PRINT_SERVICE) as PrintManager
                                    val job = manager.print(title, v.createPrintDocumentAdapter(title),
                                        PrintAttributes.Builder().setMediaSize(PrintAttributes.MediaSize.ISO_A4).build())
                                    val handler = android.os.Handler(mainLooper)
                                    fun checkJob() {
                                        if (isDestroyed) return
                                        if (job.isCompleted || job.isCancelled || job.isFailed) {
                                            printViews.remove(v)
                                            v.destroy()
                                        } else {
                                            handler.postDelayed({ checkJob() }, 3000)
                                        }
                                    }
                                    handler.postDelayed({ checkJob() }, 3000)
                                    reply.success(null)
                                } catch (e: Exception) {
                                    printViews.remove(v)
                                    v.destroy()
                                    reply.error("print", e.message, null)
                                }
                            }
                        }
                        view.loadDataWithBaseURL(null, html, "text/html", "UTF-8", null)
                    }
                    else -> reply.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 801) return
        val reply = csvReply ?: return
        csvReply = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            reply.success(null)
            return
        }
        Thread {
            try {
                val bytes = ByteArrayOutputStream()
                requireNotNull(contentResolver.openInputStream(uri)).use { input ->
                    val buffer = ByteArray(8192)
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        require(bytes.size() + count <= 256 * 1024) { "CSV exceeds 256 KB." }
                        bytes.write(buffer, 0, count)
                    }
                }
                val text = Charsets.UTF_8.newDecoder().decode(java.nio.ByteBuffer.wrap(bytes.toByteArray())).toString()
                runOnUiThread { reply.success(text) }
            } catch (e: Exception) {
                runOnUiThread { reply.error("csv", e.message, null) }
            }
        }.start()
    }

    override fun onDestroy() {
        printViews.forEach { it.destroy() }
        printViews.clear()
        super.onDestroy()
    }
}

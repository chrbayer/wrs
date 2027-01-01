package de.criby.wrs_app

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Android brings back an app it had ended with the link it was once opened with.
        if (savedInstanceState != null) intent = Intent(this, MainActivity::class.java)
        super.onCreate(savedInstanceState)
    }
}

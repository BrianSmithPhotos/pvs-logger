package photos.briansmith.solar

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.ui.platform.LocalContext
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {
    // The manifest's configChanges keep this activity across rotation, so a plain property holds the model.
    private val model by lazy { SolarModel(getSharedPreferences("solar", MODE_PRIVATE)) }

    // Android 17 blocks home-network connections until "Nearby devices" is granted.
    private val askLocalNetwork = registerForActivityResult(ActivityResultContracts.RequestPermission()) {
        lifecycleScope.launch { model.refresh() }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        // The permission only exists from API 37; older Android allows LAN access without it.
        if (Build.VERSION.SDK_INT >= 37 &&
            checkSelfPermission(Manifest.permission.ACCESS_LOCAL_NETWORK) != PackageManager.PERMISSION_GRANTED) {
            askLocalNetwork.launch(Manifest.permission.ACCESS_LOCAL_NETWORK)
        }
        // Same pace as the logger: every 60 s, and only while the app is on screen.
        lifecycleScope.launch {
            repeatOnLifecycle(Lifecycle.State.STARTED) {
                while (true) {
                    model.refresh()
                    delay(60_000)
                }
            }
        }
        setContent {
            MaterialTheme(colorScheme = dynamicDarkColorScheme(LocalContext.current), typography = solarTypography()) {
                Scaffold { padding -> SolarScreen(model, padding, onServerSaved = { lifecycleScope.launch { model.refresh() } }) }
            }
        }
    }
}

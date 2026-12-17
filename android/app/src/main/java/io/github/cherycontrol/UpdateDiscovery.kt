package io.github.cherycontrol

import android.content.Context
import android.os.Handler
import android.os.Looper
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

object UpdateDiscovery {
    @Volatile var offer: UpdateOffer?=null; private set
    private val checked=AtomicBoolean(false)
    fun check(context: Context,done: ()->Unit) {
        if(!checked.compareAndSet(false,true)) return
        val app=context.applicationContext
        val executor=Executors.newSingleThreadExecutor()
        executor.execute {
            try {
                val build=ApkUpdateVerifier.build(app.packageManager.getPackageInfo(app.packageName,0))
                offer=AppUpdateTransfer().check(build)
            } catch(_: Exception) { /* Quiet automatic checks never interrupt login or vehicle controls. */ }
            Handler(Looper.getMainLooper()).post { done() }
        }
        executor.shutdown()
    }
}

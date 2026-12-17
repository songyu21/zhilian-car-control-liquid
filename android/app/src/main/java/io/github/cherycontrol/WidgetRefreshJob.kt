package io.github.cherycontrol

import android.app.job.*
import android.content.*
import java.util.concurrent.atomic.AtomicBoolean

object WidgetRefreshSchedule {
 private const val ID=4102
 fun ensure(c: Context) {
  val scheduler=c.getSystemService(JobScheduler::class.java)
  if(WidgetStore.ids(c).isEmpty()) {scheduler.cancel(ID);return}
  if(scheduler.getPendingJob(ID)!=null) return
  scheduler.schedule(JobInfo.Builder(ID,ComponentName(c,WidgetRefreshJob::class.java))
   .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY).setPersisted(true)
   .setBackoffCriteria(15*60*1000L,JobInfo.BACKOFF_POLICY_EXPONENTIAL).setPeriodic(30*60*1000L,10*60*1000L).build())
 }
}
class WidgetRefreshRestoreReceiver: BroadcastReceiver() {
 override fun onReceive(c: Context,i: Intent) {if(i.action in setOf(Intent.ACTION_BOOT_COMPLETED,Intent.ACTION_MY_PACKAGE_REPLACED)) {runCatching {WidgetRefreshSchedule.ensure(c)};runCatching {VehicleWidgetProvider.renderAll(c)}}}
}
/** This job has no command submission or receipt polling path. */
class WidgetRefreshJob: JobService() {
 private var stopped=AtomicBoolean(false)
 override fun onStartJob(p: JobParameters): Boolean {
  val stop=AtomicBoolean(false);stopped=stop
  VehicleExecution.executor.execute {
   var retry=false
   try {
    val provider=VehicleProviders.active(this);val account=WidgetStore.currentAccount(this,provider)
    if(account!=null && !stop.get()) {
     val service=VehicleProviders.service(this,provider)
     WidgetFollow.apply(this)
     val store=WidgetStore(this)
     val source=object: WidgetReadOnlySource {
      override fun restore()=service.restore()
      override fun account()=service.accountTag()
      override fun hasPending()=service.pending!=null
      override fun vehicles()=service.vehicles().map {it.optString("vin")}.toSet()
      override fun state(vin: String)=service.state(vin)
     }
     retry=WidgetRefreshPass.run(WidgetStore.ids(this).toList().mapNotNull {runCatching {store.read(it)}.getOrNull()}.filter {WidgetFollow.matches(it,WidgetFollow.target(this))},provider,account,source,
      {stop.get()}, {VehicleProviders.active(this)==provider && WidgetStore.currentAccount(this,provider)==account},store::read,store::replace)

    }
   } catch(_: Exception) {retry=true}
   finally {runCatching {VehicleWidgetProvider.renderAll(this)};if(!stop.get()) jobFinished(p,retry)}
  };return true
 }
 override fun onStopJob(p: JobParameters): Boolean {stopped.set(true);return true}
}
object WidgetFreshness {
 fun expired(snapshot: org.json.JSONObject,now: Long=System.currentTimeMillis()): Boolean {val at=snapshot.optLong("_widgetFetchedAt",0);return at<=0 || now-at>=60*60*1000L}
 fun label(snapshot: org.json.JSONObject,now: Long=System.currentTimeMillis()): String {
  val at=snapshot.optLong("_widgetFetchedAt",0)
  if(at<=0) return "尚无刷新时间 · 点击刷新"
  val time=java.text.SimpleDateFormat("MM-dd HH:mm",java.util.Locale.CHINA).format(java.util.Date(at))
  return "刷新 $time"+(if(now-at>=60*60*1000L) " · 数据已过期" else "")
 }
}

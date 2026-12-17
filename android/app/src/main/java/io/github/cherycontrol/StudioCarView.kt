package io.github.cherycontrol
import android.content.Context
import android.view.Gravity
import android.view.MotionEvent
import android.widget.*
import org.json.JSONObject

/** Local car presentation and wheel anchors only; this view never sends vehicle commands. */
class StudioCarView(context: Context,provider: String,vin: String,snapshot: JSONObject,calibrating: Boolean=false,car: JSONObject=JSONObject().put("platform",provider),onCustomize: (()->Unit)?=null): FrameLayout(context) {
 private val ui=UiKit(context)
 init {
  background=ui.shape(if(ui.light) 0xFFE6EAF0.toInt() else 0xFF1E2126.toInt(),20,ui.border)
  clipToOutline=true
  val prefs=context.getSharedPreferences("studio_wheel_anchors",Context.MODE_PRIVATE)
  val image=ImageView(context).apply {val custom=VehicleStickers.load(context,provider,vin);if(custom!=null)setImageBitmap(custom) else setImageResource(if(ui.light)R.drawable.studio_suv_light else R.drawable.studio_suv);scaleType=ImageView.ScaleType.FIT_CENTER;contentDescription="爱车车图"}
  addView(image,LayoutParams(-1,-1))
  if(!calibrating) {var startX=0f;var startY=0f
   image.setOnTouchListener {_,event->when(event.actionMasked) {
    MotionEvent.ACTION_DOWN->{startX=event.rawX;startY=event.rawY;true}
    MotionEvent.ACTION_MOVE->{image.translationX=((event.rawX-startX)*.08f).coerceIn(-ui.dp(12).toFloat(),ui.dp(12).toFloat());image.translationY=((event.rawY-startY)*.04f).coerceIn(-ui.dp(6).toFloat(),ui.dp(6).toFloat());true}
    MotionEvent.ACTION_UP,MotionEvent.ACTION_CANCEL->{image.animate().translationX(0f).translationY(0f).setDuration(220).start();image.performClick();true};else->false}
   }
  }

  val unit=context.getSharedPreferences("appearance",Context.MODE_PRIVATE).getString("pressureUnit","bar") ?: "bar"
  val anchors=listOf(.76f to .14f,.66f to .86f,.08f to .14f,.08f to .86f)
  var show=context.getSharedPreferences("appearance",Context.MODE_PRIVATE).getBoolean("showTyres",true)
  val badges=mutableListOf<android.view.View>()
  val coords=mutableListOf<Pair<Float,Float>>()
  val pad=ui.dp(8).toFloat()
  val compactFont=context.resources.configuration.fontScale>1.12f
  fun layoutBadges() {
   if(width<=0 || height<=0 || badges.isEmpty()) return
   val xs=FloatArray(badges.size)
   val ys=FloatArray(badges.size)
   for(i in badges.indices) {
    val b=badges[i]
    val maxX=(width-b.width-pad*2).coerceAtLeast(0f)
    val maxY=(height-b.height-pad*2).coerceAtLeast(0f)
    xs[i]=pad+maxX*coords[i].first
    ys[i]=pad+maxY*coords[i].second
   }
   if(!calibrating && badges.size==4) {
    val gap=ui.dp(6).toFloat()
    fun separateVertical(topIdx: Int,bottomIdx: Int) {
     val topB=badges[topIdx];val botB=badges[bottomIdx]
     if(topB.width==0 || botB.width==0) return
     val xOverlap=xs[topIdx]<xs[bottomIdx]+botB.width+gap && xs[bottomIdx]<xs[topIdx]+topB.width+gap
     val yOverlap=ys[topIdx]+topB.height+gap>ys[bottomIdx] && ys[bottomIdx]+botB.height+gap>ys[topIdx]
     if(xOverlap && yOverlap) {
      val upper=if(ys[topIdx]<=ys[bottomIdx]) topIdx else bottomIdx
      val lower=if(upper==topIdx) bottomIdx else topIdx
      val needed=badges[upper].height+gap-(ys[lower]-ys[upper])
      if(needed>0f) {
       ys[upper]=(ys[upper]-needed/2f).coerceAtLeast(pad)
       ys[lower]=(ys[upper]+badges[upper].height+gap).coerceAtMost((height-badges[lower].height-pad).coerceAtLeast(pad))
       ys[upper]=(ys[lower]-badges[upper].height-gap).coerceAtLeast(pad)
      }
     }
    }
    separateVertical(0,1)
    separateVertical(2,3)
   }
   for(i in badges.indices) {
    badges[i].translationX=xs[i]
    badges[i].translationY=ys[i]
   }
  }
  val stageBadges=HomeTopLayoutStore.load(context).stageBadges
  val visibleBadges=if(calibrating) stageBadges else stageBadges.filter { it.enabled }
  visibleBadges.forEachIndexed {index,cfg->
   val anchorIndex=when(cfg.id) {"frontLeft"->0;"frontRight"->1;"backLeft"->2;else->3}
   val key="$provider:$vin:${cfg.id}";val a=anchors[anchorIndex]
   var x=prefs.getFloat(key+":x",a.first).takeIf {it.isFinite()}?.coerceIn(0f,1f) ?: a.first;var y=prefs.getFloat(key+":y",a.second).takeIf {it.isFinite()}?.coerceIn(0f,1f) ?: a.second
   val resolved=HomeTopLayoutStore.resolveStageBadge(cfg,car,snapshot,unit,ui)
   val badge=ui.column().apply {
    val hPad=ui.dp(if(compactFont) 6 else 8);val vPad=ui.dp(if(compactFont) 4 else 5)
    setPadding(hPad,vPad,hPad,vPad)
    val badgeBg=android.graphics.Color.argb(if(ui.light) 236 else 226,android.graphics.Color.red(ui.card),android.graphics.Color.green(ui.card),android.graphics.Color.blue(ui.card))
    background=ui.shape(badgeBg,10,if(resolved.isWarning)ui.orange else ui.border)
    elevation=ui.dp(2).toFloat();contentDescription=resolved.subtitleText
   }
   val topRow=ui.row().apply {gravity=Gravity.CENTER_VERTICAL}
   val dot=android.view.View(context).apply {background=ui.shape(resolved.dotColor,99)}
   topRow.addView(dot,LinearLayout.LayoutParams(ui.dp(5),ui.dp(5)));ui.gap(topRow,4)
   ui.label(topRow,resolved.valueText,if(compactFont) 10f else 11f,if(resolved.isWarning)ui.orange else ui.white,true).apply {maxLines=1}
   if(resolved.unitText.isNotEmpty()) {ui.gap(topRow,2);ui.label(topRow,resolved.unitText,8.5f,ui.secondary).apply {maxLines=1}}
   badge.addView(topRow)
   ui.label(badge,resolved.subtitleText,if(compactFont) 8f else 8.5f,ui.secondary).apply {maxLines=1}
   badges.add(badge);coords.add(x to y);badge.visibility=if(show || calibrating)VISIBLE else GONE
   addView(badge,LayoutParams(-2,-2))
   badge.addOnLayoutChangeListener {_,_,_,_,_,_,_,_,_->layoutBadges()}
   if(calibrating) {var downX=0f;var downY=0f;var startX=0f;var startY=0f
    badge.setOnTouchListener {_,event->when(event.actionMasked) {
     MotionEvent.ACTION_DOWN->{parent?.requestDisallowInterceptTouchEvent(true);downX=event.rawX;downY=event.rawY;startX=badge.translationX;startY=badge.translationY;true}
     MotionEvent.ACTION_MOVE->{x=((startX+event.rawX-downX-pad)/(width-badge.width-pad*2).coerceAtLeast(1f)).coerceIn(0f,1f);y=((startY+event.rawY-downY-pad)/(height-badge.height-pad*2).coerceAtLeast(1f)).coerceIn(0f,1f);coords[index]=x to y;layoutBadges();true}
     MotionEvent.ACTION_UP->{prefs.edit().putFloat(key+":x",x).putFloat(key+":y",y).apply();parent?.requestDisallowInterceptTouchEvent(false);true}
     MotionEvent.ACTION_CANCEL->{parent?.requestDisallowInterceptTouchEvent(false);true};else->false}
    }
   } else if(onCustomize!=null) {
    badge.isLongClickable=true
    badge.setOnLongClickListener { onCustomize(); true }
   }
  }
  addOnLayoutChangeListener {_,_,_,_,_,_,_,_,_->layoutBadges()}
  if(!calibrating) {
   val toggleBg=android.graphics.Color.argb(if(ui.light) 230 else 210,android.graphics.Color.red(ui.card),android.graphics.Color.green(ui.card),android.graphics.Color.blue(ui.card))
   val toggleShape=ui.shape(toggleBg,20,if(show) ui.mint else ui.border)
   val toggle=ui.text("胎压",11f,if(show) ui.mint else ui.secondary,true).apply {
    background=toggleShape
    setPadding(ui.dp(10),ui.dp(5),ui.dp(10),ui.dp(5))
    contentDescription="切换胎压显示"
   }
   ui.interactive(toggle) {
    show=!show
    context.getSharedPreferences("appearance",Context.MODE_PRIVATE).edit().putBoolean("showTyres",show).apply()
    badges.forEach {it.visibility=if(show)VISIBLE else GONE}
    toggle.setTextColor(if(show) ui.mint else ui.secondary)
    toggleShape.setStroke(ui.dp(1),if(show) ui.mint else ui.border)
   }
   addView(toggle,LayoutParams(-2,-2,Gravity.TOP or Gravity.END).apply {topMargin=ui.dp(10);rightMargin=ui.dp(10)})
  }
 }
}

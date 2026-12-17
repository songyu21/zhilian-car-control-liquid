package io.github.cherycontrol

import android.animation.Animator
import android.animation.ObjectAnimator
import android.animation.ValueAnimator
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.text.TextUtils
import android.view.Gravity
import android.view.View
import android.view.animation.AccelerateDecelerateInterpolator
import android.view.animation.LinearInterpolator
import android.widget.*
import java.util.concurrent.Executors

class SupporterBoardActivity: Activity() {
    private val ui by lazy { UiKit(this) }
    private val worker = Executors.newSingleThreadExecutor()
    private val animators = mutableListOf<Animator>()
    private var generation = 0
    private var loading = false
    private var feed: SupporterFeed? = null
    private var failure: String? = null

    private data class PodiumStyle(
        val badge: String,
        val medal: String,
        val primary: Int,
        val glowTop: Int,
        val borderColor: Int
    )

    override fun onCreate(state: Bundle?) { super.onCreate(state) }
    override fun onResume() { super.onResume(); load() }
    override fun onStop() {
        generation++
        loading = false
        clearAnimators()
        feed = null
        super.onStop()
    }
    override fun onDestroy() {
        clearAnimators()
        worker.shutdownNow()
        super.onDestroy()
    }

    private fun clearAnimators() {
        animators.forEach { it.cancel() }
        animators.clear()
    }

    private fun load() {
        if (loading) return
        val id = ++generation
        loading = true
        feed = null
        failure = null
        render()
        worker.execute {
            val result = runCatching { SupporterFeed.fetch() }
            runOnUiThread {
                if (!isDestroyed && !isFinishing && id == generation) {
                    loading = false
                    feed = result.getOrNull()
                    failure = result.exceptionOrNull()?.let {
                        if (it is IllegalStateException) it.message else "公示数据暂时无法获取，请稍后重试。"
                    }
                    render()
                }
            }
        }
    }

    private fun podiumStyle(rank: Int): PodiumStyle = when (rank) {
        1 -> PodiumStyle(
            badge = "榜首",
            medal = "👑",
            primary = 0xFFF5C440.toInt(),
            glowTop = if (ui.light) 0x33F5C440 else 0x38F5C440,
            borderColor = 0xCCF5C440.toInt()
        )
        2 -> PodiumStyle(
            badge = "榜眼",
            medal = "🥈",
            primary = if (ui.light) 0xFF6B7B8F.toInt() else 0xFFC7D3E3.toInt(),
            glowTop = if (ui.light) 0x268FA1B8 else 0x2EC7D3E3,
            borderColor = if (ui.light) 0x998FA1B8.toInt() else 0xAAC7D3E3.toInt()
        )
        else -> PodiumStyle(
            badge = "探花",
            medal = "🥉",
            primary = 0xFFD98C57.toInt(),
            glowTop = if (ui.light) 0x26D98C57 else 0x2ED98C57,
            borderColor = 0xAAD98C57.toInt()
        )
    }

    private fun render() {
        clearAnimators()
        val body = ui.column().apply { setPadding(ui.dp(18), ui.dp(14), ui.dp(18), ui.dp(28)) }
        val scroll = RefreshScrollView(this).apply {
            setBackgroundColor(ui.bg)
            addView(body)
            canRefresh = { !loading }
            onRefresh = { load() }
        }
        setContentView(scroll)
        ui.fitSystemBars(this, scroll)

        // Header Bar + Gold "去支持" CTA
        val head = ui.row()
        head.addView(ui.iconButton(R.drawable.ic_back, "返回") { finish() })
        ui.gap(head, 12)
        val titleCol = ui.column()
        ui.label(titleCol, "👑 荣耀支持榜", 21f, ui.white, true)
        ui.space(titleCol, 2)
        ui.label(titleCol, "App 完全免费，感谢每一份自愿支持", 12f, ui.secondary)
        ui.weighted(head, titleCol)
        ui.gap(head, 8)
        val sponsorCta = ui.text("去支持", 13f, Color.BLACK, true).apply {
            gravity = Gravity.CENTER
            setPadding(ui.dp(14), ui.dp(8), ui.dp(14), ui.dp(8))
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(0xFFFACC57.toInt(), 0xFFE09E2E.toInt())
            ).apply { cornerRadius = ui.dp(20).toFloat() }
            elevation = ui.dp(3).toFloat()
            ui.interactive(this) { startActivity(Intent(this@SupporterBoardActivity, AuthorSponsorActivity::class.java)) }
        }
        head.addView(sponsorCta)
        body.addView(head)
        ui.space(body, 20)

        feed?.let { f ->
            // Summary & Progress Card
            if (f.total != null || f.goal != null || f.notes.isNotEmpty()) {
                body.addView(buildSummaryCard(f))
                ui.space(body, 20)
            }

            if (f.entries.isEmpty()) {
                val empty = ui.panel(24, ui.card, 20).apply { gravity = Gravity.CENTER_HORIZONTAL }
                ui.label(empty, "👑", 32f, 0xFFF5C440.toInt()).apply { gravity = Gravity.CENTER }
                ui.space(empty, 8)
                ui.label(empty, "虚位以待", 17f, ui.white, true).apply { gravity = Gravity.CENTER }
                ui.space(empty, 6)
                ui.label(empty, "成为第一位点亮荣耀榜的支持者吧。", 13f, ui.secondary).apply { gravity = Gravity.CENTER }
                body.addView(empty)
            } else {
                val rankedTopThree = f.entries.take(3).mapIndexedNotNull { idx, item ->
                    if (item.amountCents != null) Pair(idx + 1, item) else null
                }
                val podiumIds = rankedTopThree.map { it.second.id }.toSet()
                val remaining = f.entries.mapIndexedNotNull { idx, item ->
                    if (podiumIds.contains(item.id)) null else Pair(idx + 1, item)
                }

                // Top-3 Podium Stage (2nd | 1st Elevated | 3rd)
                if (rankedTopThree.isNotEmpty()) {
                    body.addView(buildPodiumSection(rankedTopThree))
                    ui.space(body, 16)
                }

                // Featured Messages from Top 3
                val topMessages = rankedTopThree.filter { it.second.message.isNotEmpty() }
                if (topMessages.isNotEmpty()) {
                    topMessages.forEach { (rank, record) ->
                        body.addView(buildTopMessageCard(rank, record))
                        ui.space(body, 8)
                    }
                    ui.space(body, 10)
                }

                // Remaining Entries (Rank 4+)
                if (remaining.isNotEmpty()) {
                    ui.label(body, "更多支持者", 13f, ui.secondary, true)
                    ui.space(body, 10)
                    val listCard = ui.panel(0, ui.card, 20)
                    remaining.forEachIndexed { idx, (rank, record) ->
                        if (idx > 0) ui.line(listCard, 56)
                        listCard.addView(buildSupporterRow(rank, record))
                    }
                    body.addView(listCard)
                }
            }
        }

        if (loading) {
            val loadBox = ui.column().apply { gravity = Gravity.CENTER_HORIZONTAL; setPadding(0, ui.dp(28), 0, ui.dp(28)) }
            loadBox.addView(ProgressBar(this))
            ui.space(loadBox, 10)
            ui.label(loadBox, "正在获取荣耀榜单…", 13f, ui.secondary)
            body.addView(loadBox)
        }

        failure?.let { msg ->
            val errCard = ui.panel(20, ui.card, 20).apply { gravity = Gravity.CENTER_HORIZONTAL }
            ui.label(errCard, msg, 14f, ui.secondary).apply { gravity = Gravity.CENTER }
            body.addView(errCard)
        }

        ui.space(body, 18)
        body.addView(ui.action(if (failure != null) "重新获取" else "刷新榜单", false, !loading) { load() })
        ui.space(body, 14)
        ui.label(body, "仅公示已确认到账并同意公示的记录，支持匿名与隐藏金额。如需更正或撤回，请联系作者。", 11f, ui.secondary)
    }

    private fun buildSummaryCard(f: SupporterFeed): View {
        val card = ui.panel(18, ui.card, 20)
        val topRow = ui.row()
        val leftCol = ui.column()
        ui.label(leftCol, if (f.hasHiddenAmounts) "已公开金额合计" else "累计支持", 12f, ui.secondary)
        ui.space(leftCol, 4)
        ui.label(leftCol, SupporterFeed.currency(f.total), 28f, 0xFFF5C440.toInt(), true)
        ui.weighted(topRow, leftCol)

        if (f.goal != null) {
            val rightCol = ui.column().apply { gravity = Gravity.END }
            ui.label(rightCol, "目标金额", 12f, ui.secondary)
            ui.space(rightCol, 4)
            ui.label(rightCol, SupporterFeed.currency(f.goal), 16f, ui.white, true)
            topRow.addView(rightCol)
        }
        card.addView(topRow)

        f.progress?.let { p ->
            ui.space(card, 14)
            val track = FrameLayout(this).apply {
                background = ui.shape(if (ui.light) 0x18000000 else 0x24FFFFFF, 4)
                layoutParams = LinearLayout.LayoutParams(-1, ui.dp(7))
                clipToOutline = true
            }
            val fill = View(this).apply {
                background = GradientDrawable(
                    GradientDrawable.Orientation.LEFT_RIGHT,
                    intArrayOf(0xFFFACC57.toInt(), ui.mint)
                ).apply { cornerRadius = ui.dp(4).toFloat() }
            }
            track.addView(fill, FrameLayout.LayoutParams(0, -1))
            track.post {
                val targetWidth = (track.width * p.coerceIn(0.0, 1.0)).toInt().coerceAtLeast(ui.dp(8))
                fill.layoutParams = FrameLayout.LayoutParams(targetWidth, -1)
            }
            card.addView(track)
            ui.space(card, 8)
            ui.label(
                card,
                if (p >= 1.0) "目标已达成，感谢每一位支持者" else "已完成 ${"%.1f".format(p * 100)}%",
                12f,
                ui.secondary
            )
        }

        if (f.notes.isNotEmpty()) {
            ui.space(card, 12)
            ui.line(card, 0)
            ui.space(card, 10)
            ui.label(card, f.notes, 13f, ui.secondary)
        }
        return card
    }

    private fun buildPodiumSection(topThree: List<Pair<Int, PublicSupporter>>): View {
        val first = topThree.firstOrNull { it.first == 1 }
        val second = topThree.firstOrNull { it.first == 2 }
        val third = topThree.firstOrNull { it.first == 3 }

        val row = ui.row().apply {
            gravity = Gravity.BOTTOM
            setPadding(0, ui.dp(6), 0, 0)
        }
        val ordered = listOfNotNull(second, first, third)
        ordered.forEachIndexed { idx, (rank, record) ->
            if (idx > 0) ui.gap(row, 8)
            val card = buildPodiumCard(rank, record, isChampion = rank == 1)
            val weight = if (rank == 1) 1.15f else 1f
            row.addView(card, LinearLayout.LayoutParams(0, -2, weight))
        }
        return row
    }

    private fun buildPodiumCard(rank: Int, record: PublicSupporter, isChampion: Boolean): View {
        val style = podiumStyle(rank)
        val container = ShimmerPodiumCard(this, ui.card, style.glowTop, style.borderColor, style.primary, ui.dp(18).toFloat(), isChampion)
        if (ValueAnimator.areAnimatorsEnabled()) {
            container.startShimmer(animators)
        }

        val inner = ui.column().apply {
            gravity = Gravity.CENTER_HORIZONTAL
            val padV = if (isChampion) 16 else 12
            setPadding(ui.dp(8), ui.dp(padV), ui.dp(8), ui.dp(padV))
            minimumHeight = ui.dp(if (isChampion) 174 else 148)
        }

        // Medal / Floating Crown
        val medalView = ui.text(style.medal, if (isChampion) 26f else 21f, style.primary, true).apply {
            gravity = Gravity.CENTER
        }
        if (isChampion && ValueAnimator.areAnimatorsEnabled()) {
            val bob = ObjectAnimator.ofFloat(medalView, "translationY", 0f, -ui.dp(4).toFloat()).apply {
                duration = 1600
                repeatCount = ValueAnimator.INFINITE
                repeatMode = ValueAnimator.REVERSE
                interpolator = AccelerateDecelerateInterpolator()
                start()
            }
            animators.add(bob)
        }
        inner.addView(medalView)
        ui.space(inner, 6)

        // Rank Badge Pill
        val badge = ui.text(style.badge, 10f, if (rank == 1) Color.BLACK else style.primary, true).apply {
            gravity = Gravity.CENTER
            setPadding(ui.dp(8), ui.dp(3), ui.dp(8), ui.dp(3))
            background = if (rank == 1) {
                GradientDrawable(
                    GradientDrawable.Orientation.LEFT_RIGHT,
                    intArrayOf(0xFFFFE380.toInt(), 0xFFD69E29.toInt())
                ).apply { cornerRadius = ui.dp(12).toFloat() }
            } else {
                ui.shape(Color.argb(38, Color.red(style.primary), Color.green(style.primary), Color.blue(style.primary)), 12)
            }
        }
        inner.addView(badge)
        ui.space(inner, if (isChampion) 10 else 8)

        // Supporter Name
        val nameView = ui.text(record.name, if (isChampion) 14f else 13f, ui.white, true).apply {
            gravity = Gravity.CENTER
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
        }
        inner.addView(nameView, LinearLayout.LayoutParams(-1, -2))
        ui.space(inner, 4)

        // Amount
        val amountView = ui.text(record.amountText, if (isChampion) 16f else 14f, style.primary, true).apply {
            gravity = Gravity.CENTER
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
        }
        inner.addView(amountView, LinearLayout.LayoutParams(-1, -2))
        ui.space(inner, 4)

        // Date
        val dateView = ui.text(record.date, 10f, ui.secondary).apply {
            gravity = Gravity.CENTER
            maxLines = 1
        }
        inner.addView(dateView, LinearLayout.LayoutParams(-1, -2))

        container.addView(inner, FrameLayout.LayoutParams(-1, -2))
        return container
    }

    private fun buildTopMessageCard(rank: Int, record: PublicSupporter): View {
        val style = podiumStyle(rank)
        val borderTint = Color.argb(90, Color.red(style.primary), Color.green(style.primary), Color.blue(style.primary))
        val row = ui.row().apply {
            gravity = Gravity.TOP
            background = ui.shape(ui.card, 14, borderTint)
            setPadding(ui.dp(12), ui.dp(12), ui.dp(12), ui.dp(12))
            if (ui.light) elevation = ui.dp(1).toFloat()
        }
        val tag = ui.text("TOP $rank", 10f, style.primary, true).apply {
            background = ui.shape(Color.argb(45, Color.red(style.primary), Color.green(style.primary), Color.blue(style.primary)), 12)
            setPadding(ui.dp(8), ui.dp(3), ui.dp(8), ui.dp(3))
        }
        row.addView(tag)
        ui.gap(row, 10)
        val col = ui.column()
        ui.label(col, record.name, 13f, ui.white, true)
        ui.space(col, 3)
        ui.label(col, "“${record.message}”", 13f, ui.secondary)
        ui.weighted(row, col)
        return row
    }

    private fun buildSupporterRow(rank: Int, record: PublicSupporter): View {
        val row = ui.row().apply {
            setPadding(ui.dp(16), ui.dp(12), ui.dp(16), ui.dp(12))
        }
        val badge = ui.text(String.format("%02d", rank), 12f, ui.secondary, true).apply {
            gravity = Gravity.CENTER
            background = ui.shape(ui.tileSurface, 14)
        }
        row.addView(badge, LinearLayout.LayoutParams(ui.dp(28), ui.dp(28)))
        ui.gap(row, 12)
        val col = ui.column()
        ui.label(col, record.name, 15f, ui.white, true)
        if (record.message.isNotEmpty()) {
            ui.space(col, 3)
            ui.label(col, record.message, 12f, ui.secondary).apply {
                maxLines = 2
                ellipsize = TextUtils.TruncateAt.END
            }
        }
        ui.space(col, 3)
        ui.label(col, record.date, 11f, ui.secondary)
        ui.weighted(row, col)
        ui.gap(row, 10)
        row.addView(ui.text(record.amountText, 14f, ui.mint, true))
        return row
    }

    /** Metallic pedestal card with animated diagonal shimmer sweep. */
    private class ShimmerPodiumCard(
        context: Context,
        private val baseColor: Int,
        private val glowTopColor: Int,
        private val borderColor: Int,
        private val shimmerTint: Int,
        private val radiusPx: Float,
        private val isChampion: Boolean
    ) : FrameLayout(context) {
        private val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG)
        private val shimmerPaint = Paint(Paint.ANTI_ALIAS_FLAG)
        private val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            color = borderColor
            strokeWidth = (if (isChampion) 2f else 1.2f) * context.resources.displayMetrics.density
        }
        private val rect = RectF()
        private var shimmerProgress = -0.6f

        init {
            setWillNotDraw(false)
            if (isChampion) {
                elevation = 6f * context.resources.displayMetrics.density
            }
        }

        fun startShimmer(collector: MutableList<Animator>) {
            val anim = ValueAnimator.ofFloat(-0.6f, 1.6f).apply {
                duration = if (isChampion) 2800L else 3600L
                repeatCount = ValueAnimator.INFINITE
                repeatMode = ValueAnimator.RESTART
                interpolator = LinearInterpolator()
                addUpdateListener {
                    shimmerProgress = it.animatedValue as Float
                    invalidate()
                }
                start()
            }
            collector.add(anim)
        }

        override fun onDraw(canvas: Canvas) {
            val w = width.toFloat()
            val h = height.toFloat()
            if (w <= 0f || h <= 0f) return
            val inset = borderPaint.strokeWidth / 2f
            rect.set(inset, inset, w - inset, h - inset)

            // Base fill
            bgPaint.shader = null
            bgPaint.color = baseColor
            canvas.drawRoundRect(rect, radiusPx, radiusPx, bgPaint)

            // Top metallic tint gradient
            bgPaint.shader = LinearGradient(
                0f, 0f, 0f, h * 0.72f,
                intArrayOf(glowTopColor, Color.TRANSPARENT),
                floatArrayOf(0f, 1f),
                Shader.TileMode.CLAMP
            )
            canvas.drawRoundRect(rect, radiusPx, radiusPx, bgPaint)

            // Animated diagonal shimmer band
            val bandW = w * 0.45f
            val x0 = shimmerProgress * (w + bandW) - bandW
            val shimmerColor = Color.argb(
                if (isChampion) 58 else 36,
                Color.red(shimmerTint),
                Color.green(shimmerTint),
                Color.blue(shimmerTint)
            )
            shimmerPaint.shader = LinearGradient(
                x0, 0f, x0 + bandW, h * 0.4f,
                intArrayOf(Color.TRANSPARENT, shimmerColor, Color.TRANSPARENT),
                floatArrayOf(0f, 0.5f, 1f),
                Shader.TileMode.CLAMP
            )
            canvas.drawRoundRect(rect, radiusPx, radiusPx, shimmerPaint)

            // Metallic stroke border
            canvas.drawRoundRect(rect, radiusPx, radiusPx, borderPaint)
            super.onDraw(canvas)
        }
    }
}

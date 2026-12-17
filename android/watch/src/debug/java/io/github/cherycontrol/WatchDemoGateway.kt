package io.github.cherycontrol

import io.github.cheryvehiclesdk.CommandTicket
import io.github.cheryvehiclesdk.CommandResult
import org.json.JSONObject

/** Debug-only, entirely in memory: never creates a network client or reads real credentials. */
class WatchDemoGateway : VehicleGateway {
    private val vin = "LTEST123456789012"
    private var data = JSONObject().put("doorLock","0").put("airState","1").put("mileageSurplus","528").put("oilSurplus","76").put("time","离线演示")
    override var pending: CommandTicket? = null
    private var action: Action? = null
    override fun restore() = true
    override fun accountTag() = "offline-watch-demo"
    override fun login(phone: String,secret: String,sms: Boolean) = error("演示无需登录")
    override fun sms(phone: String,slider: JSONObject?) = error("演示不发送短信")
    override fun vehicles() = listOf(JSONObject().put("vin",vin).put("vehicleName","演示车辆").put("platform","0"))
    override fun state(vin: String): JSONObject {check(vin == this.vin);return JSONObject(data.toString())}
    override fun location(vin: String): Pair<Double,Double> = error("演示不查询位置")
    override fun submit(action: Action,vin: String,temperature: Int,minutes: Int) {
        check(pending == null && vin == this.vin)
        check(action in listOf(Action.LOCK,Action.UNLOCK,Action.FIND,Action.AIR_ON,Action.AIR_OFF))
        this.action = action
        pending = CommandTicket(vin,"offline-1",action.name)
    }
    override fun receipt(wait: Boolean): CommandResult {
        check(pending != null)
        when(action) {
            Action.LOCK -> data.put("doorLock","0")
            Action.UNLOCK -> data.put("doorLock","1")
            Action.AIR_ON -> data.put("airState","0")
            Action.AIR_OFF -> data.put("airState","1")
            else -> Unit
        }
        pending = null
        return CommandResult("success",message="离线演示，无真实车控")
    }
    override fun dismissPending(expected: CommandTicket) {check(pending == expected);pending = null}
    override fun logout() {}
}

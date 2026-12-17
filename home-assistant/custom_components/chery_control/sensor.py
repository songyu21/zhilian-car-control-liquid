from homeassistant.components.sensor import SensorEntity, SensorEntityDescription
from homeassistant.helpers.update_coordinator import CoordinatorEntity
from homeassistant.helpers.entity import DeviceInfo
from .const import DOMAIN

DESCRIPTIONS = tuple(SensorEntityDescription(key=key, name=name, native_unit_of_measurement=unit)
    for key, name, unit in (
        ("door_lock", "门锁状态", None), ("engine", "发动机状态", None),
        ("air", "空调状态", None), ("odometer", "总里程", "km"),
        ("fuel_percent", "油量", "%"), ("remaining_range", "续航", "km"),
        ("data_time", "云端数据时间", None)))

async def async_setup_entry(hass, entry, async_add_entities):
    coordinator = entry.runtime_data
    async_add_entities(CherySensor(coordinator, vin, description)
        for vin in coordinator.data for description in DESCRIPTIONS)

class CherySensor(CoordinatorEntity, SensorEntity):
    _attr_has_entity_name = True

    def __init__(self, coordinator, vin, description):
        super().__init__(coordinator)
        self.vin = vin
        self.entity_description = description
        self._attr_unique_id = f"{coordinator.entry.unique_id}_{vin}_{description.key}"
        self._attr_device_info = DeviceInfo(identifiers={(DOMAIN, vin)},
            name="奇瑞车辆 · " + vin[-4:], manufacturer="Chery")

    @property
    def available(self):
        return super().available and self.vin in self.coordinator.data

    @property
    def native_value(self):
        value = self.coordinator.data.get(self.vin, {}).get(self.entity_description.key)
        return None if value == "unknown" else value

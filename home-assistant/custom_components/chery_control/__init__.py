from datetime import timedelta
import logging
from chery_vehicle_sdk import CheryClient
from chery_vehicle_sdk.models import Session
from chery_vehicle_sdk.errors import AuthenticationError, CheryError
from homeassistant.exceptions import ConfigEntryAuthFailed
from homeassistant.helpers.update_coordinator import DataUpdateCoordinator, UpdateFailed
from .const import DOMAIN, PLATFORMS

_LOGGER = logging.getLogger(__name__)

class CheryCoordinator(DataUpdateCoordinator):
    def __init__(self, hass, entry):
        super().__init__(hass, _LOGGER, name=DOMAIN, update_interval=timedelta(minutes=5))
        self.entry = entry
        self.client = CheryClient()
        self.client.session = Session.from_cache(entry.data["session"])

    def _read(self):
        return {str(car["vin"]): self.client.state(vin=car["vin"]).summary()
                for car in self.client.vehicles()}

    async def _async_update_data(self):
        try:
            data = await self.hass.async_add_executor_job(self._read)
        except AuthenticationError as err:
            raise ConfigEntryAuthFailed("请重新登录奇瑞账号") from err
        except CheryError as err:
            raise UpdateFailed("车辆云端数据读取失败") from err
        self.hass.config_entries.async_update_entry(
            self.entry, data={"session": self.client.session.to_cache()})
        return data

async def async_setup_entry(hass, entry):
    coordinator = CheryCoordinator(hass, entry)
    try:
        await coordinator.async_config_entry_first_refresh()
    except Exception:
        await hass.async_add_executor_job(coordinator.client.close)
        raise
    entry.runtime_data = coordinator
    await hass.config_entries.async_forward_entry_setups(entry, PLATFORMS)
    return True

async def async_unload_entry(hass, entry):
    if await hass.config_entries.async_unload_platforms(entry, PLATFORMS):
        await hass.async_add_executor_job(entry.runtime_data.client.close)
        return True
    return False

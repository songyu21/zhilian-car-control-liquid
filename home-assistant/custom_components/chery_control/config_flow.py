import hashlib
import voluptuous as vol
from chery_vehicle_sdk import CheryClient
from chery_vehicle_sdk.errors import AuthenticationError, CheryError
from homeassistant import config_entries
from .const import DOMAIN

class CheryConfigFlow(config_entries.ConfigFlow, domain=DOMAIN):
    VERSION = 1

    @staticmethod
    def _login(phone, password):
        with CheryClient() as client:
            client.login(phone, password)
            client.vehicles()
            return client.session.to_cache()

    async def async_step_user(self, user_input=None):
        errors = {}
        if user_input is not None:
            phone = user_input["phone"].strip()
            try:
                session = await self.hass.async_add_executor_job(
                    self._login, phone, user_input["password"])
            except AuthenticationError:
                errors["base"] = "invalid_auth"
            except CheryError:
                errors["base"] = "cannot_connect"
            else:
                await self.async_set_unique_id(hashlib.sha256(phone.encode()).hexdigest())
                self._abort_if_unique_id_configured()
                return self.async_create_entry(title="智联车控 · " + phone[-4:], data={"session": session})
        return self.async_show_form(step_id="user", data_schema=vol.Schema({
            vol.Required("phone"): str, vol.Required("password"): str}), errors=errors)

    async def async_step_reauth(self, entry_data):
        return await self.async_step_reauth_confirm()

    async def async_step_reauth_confirm(self, user_input=None):
        errors = {}
        if user_input is not None:
            entry = self._get_reauth_entry()
            phone = entry.data["session"]["phone"]
            try:
                session = await self.hass.async_add_executor_job(
                    self._login, phone, user_input["password"])
            except AuthenticationError:
                errors["base"] = "invalid_auth"
            except CheryError:
                errors["base"] = "cannot_connect"
            else:
                return self.async_update_reload_and_abort(entry, data={"session": session})
        return self.async_show_form(step_id="reauth_confirm", data_schema=vol.Schema({
            vol.Required("password"): str}), errors=errors)

package io.github.cheryvehiclesdk
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test
class CheryFeaturesTest {
 @Test fun sharedEvidence(){val fixture=JSONObject(javaClass.classLoader!!.getResourceAsStream("vehicle_capability_vectors.json")!!.bufferedReader().readText());val rows=fixture.getJSONArray("chery_feature_cases")
  for(i in 0 until rows.length()){val row=rows.getJSONObject(i);val before=row.toString();val result=VehicleCapabilities.cheryFeatures(row.getJSONObject("vehicle"),row.opt("permissions"));val expected=row.getJSONObject("expected_paths")
   for(path in expected.keys()){var actual:Any?=result;for(k in path.split('.'))actual=(actual as JSONObject).get(k);assertEquals(row.getString("name")+" "+path,expected.get(path),actual)}
   assertEquals(before,row.toString());assertFalse(result.toString().contains("synthetic-address"))
  }
  assertTrue(VehicleCapabilities.stspControls(JSONObject("""{"funs":[{"cmdCode":"00714"}]}""")).getJSONObject("controls").getJSONObject("sunroof").getBoolean("service_listed"))
 }
}

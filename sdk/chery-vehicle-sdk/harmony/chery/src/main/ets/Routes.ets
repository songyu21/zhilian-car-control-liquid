import { ControlCatalog } from './ControlCatalog';
export class Routes {
 static readonly read: string[] = ["/asd/v1/baseData/vehicle/permissions", "/asd/v1/rt/data", "/asd/v1/vehicle/charge", "/asd/v1/vehicle/drive/record", "/asd/v1/vehicle/drive/record/day", "/asd/v1/vehicle/drive/record/last", "/asd/v1/vehicle/drive/record/last/detail", "/asd/v1/vehicle/drive/record/state", "/asd/v1/vehicle/inspection", "/asd/v1/vehicle/location", "/asd/v1/vehicle/theft", "/asd/v1/vehicle/travel"];
 static readonly controls: Record<string,string> = ControlCatalog.paths();
}

/**
 * 地图选点结果传递 — 包含坐标、地址、截图路径
 */
export class PickerData {
  lat: number = 0;
  lng: number = 0;
  address: string = '';
  snapshotPath: string = '';
}

export class LocationPickerResult {
  static lat: number = 0;
  static lng: number = 0;
  static address: string = '';
  static snapshotPath: string = '';
  static hasResult: boolean = false;

  static setResult(lat: number, lng: number, address: string, snapshotPath: string = ''): void {
    LocationPickerResult.lat = lat;
    LocationPickerResult.lng = lng;
    LocationPickerResult.address = address;
    LocationPickerResult.snapshotPath = snapshotPath;
    LocationPickerResult.hasResult = true;
  }

  static consume(): PickerData | null {
    if (!LocationPickerResult.hasResult) {
      return null;
    }
    let result: PickerData = new PickerData();
    result.lat = LocationPickerResult.lat;
    result.lng = LocationPickerResult.lng;
    result.address = LocationPickerResult.address;
    result.snapshotPath = LocationPickerResult.snapshotPath;
    LocationPickerResult.hasResult = false;
    return result;
  }
}

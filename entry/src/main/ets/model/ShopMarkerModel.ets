import { mapCommon } from '@kit.MapKit';

/**
 * 地图上聚合后的店铺标记数据
 */
export class ShopMarkerClass {
  shopName: string = ''; // 店铺名称
  latitude: number = 0;
  longitude: number = 0;
  coverImage: string = ''; // 最高赞笔记的封面图（第一张）
  avgRating: number = 0; // 该位置所有笔记+评价的综合平均评分
  totalLikes: number = 0; // 最高赞笔记的点赞数
  postCount: number = 0; // 该位置笔记总数
  bestPostId: string = ''; // 最高赞笔记 ID
  category: string = ''; // 店铺分类（正餐/小吃/饮品/甜品/夜宵），用于图标
  postIds: string[] = []; // 该店铺所有笔记 ID，按点赞量降序排列

  /** 位置唯一标识 key */
  positionKey(): string {
    return `${this.latitude.toFixed(5)},${this.longitude.toFixed(5)}`;
  }

  /** 将本数据转为 MarkerOptions.position */
  position(): mapCommon.LatLng {
    return { latitude: this.latitude, longitude: this.longitude };
  }
}

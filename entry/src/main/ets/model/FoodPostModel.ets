/**
 * 评价/评论数据模型
 */
export class ReviewClass {
  id: string = '';
  postId: string = '';
  userId: string = '';
  userName: string = '';
  avatar: string = ''; // 头像路径，空 = 默认
  rating: number = 0; // 1-5 星评分
  content: string = '';
  timestamp: number = 0;
  likes: number = 0; // 评价点赞数
  replyToReviewId: string = ''; // 回复目标评论 ID，空则表示直接评论帖子
  replyToUserName: string = ''; // 回复目标用户名

  constructor(id: string, postId: string, userId: string, userName: string,
    rating: number, content: string, timestamp: number, avatar: string = '',
    replyToReviewId: string = '', replyToUserName: string = '') {
    this.id = id;
    this.postId = postId;
    this.userId = userId;
    this.userName = userName;
    this.avatar = avatar;
    this.rating = rating;
    this.content = content;
    this.timestamp = timestamp;
    this.replyToReviewId = replyToReviewId;
    this.replyToUserName = replyToUserName;
  }
}

/**
 * 美食探店帖子数据模型
 */
@Observed
export class FoodPostClass {
  @Track id: string = '';
  @Track title: string = '';
  @Track description: string = '';
  @Track imageSrc: ResourceStr = '';
  @Track imageSrcs: string[] = []; // 多图支持，最多9张
  @Track location: string = ''; // 店名
  @Track locationAddress: string = ''; // 反向地理编码的地址文本
  @Track latitude: number = 0;  // 纬度（GCJ02）
  @Track longitude: number = 0; // 经度（GCJ02）
  @Track category: string = ''; // 分类：小吃、正餐、饮品、甜品等
  @Track price: string = ''; // 人均价格
  @Track rating: number = 0; // 评分 0-5，支持半星
  @Track authorId: string = '';
  @Track authorName: string = '';
  @Track authorAvatar: string = ''; // 作者头像，空字符串 = 默认头像
  @Track timestamp: number = 0;
  @Track likes: number = 0; // 点赞数
  @Track reviews: ReviewClass[] = [];
  @Track tags: string[] = []; // 标签如 #人气推荐 #新店开业

  constructor(id: string, title: string, description: string, imageSrc: ResourceStr,
    location: string, category: string, price: string, authorId: string,
    authorName: string, timestamp: number, tags: string[],
    latitude: number = 0, longitude: number = 0) {
    this.id = id;
    this.title = title;
    this.description = description;
    this.imageSrc = imageSrc;
    this.location = location;
    this.latitude = latitude;
    this.longitude = longitude;
    this.category = category;
    this.price = price;
    this.authorId = authorId;
    this.authorName = authorName;
    this.timestamp = timestamp;
    this.tags = tags;
  }
}

/**
 * 用户数据模型
 */
export class UserClass {
  id: string = '';
  userName: string = '';      // 登录账号
  password: string = '';
  nickname: string = '';       // 展示昵称，如"用户0824"
  avatar: string = '';        // 头像图片路径，空字符串 = 默认头像
  bio: string = '';           // 个性签名
  tastePreferences: string[] = []; // 口味偏好标签
  department: string = '';    // 院系/年级
  gender: string = '';        // 性别：''=未设置, 'male'=男, 'female'=女
  postCount: number = 0;      // 发帖数
  likedCount: number = 0;     // 获赞数
  fanCount: number = 0;       // 粉丝数
  followCount: number = 0;    // 关注数
  isFirstLogin: boolean = true; // 是否首次登录
  deleted: boolean = false;     // 是否已注销
  lastLoginTime: number = 0;    // 最后登录时间戳

  constructor(id: string, userName: string, password: string, nickname?: string) {
    this.id = id;
    this.userName = userName;
    this.password = password;
    this.nickname = nickname ?? UserClass.randomNickname();
  }

  /** 获取展示名称：昵称优先，否则用账号 */
  displayName(): string {
    return this.nickname || this.userName;
  }

  /** 生成随机昵称 */
  static randomNickname(): string {
    const n = Math.floor(Math.random() * 9000) + 1000; // 1000-9999
    return '用户' + n;
  }

  /** 获取性别显示图标 */
  genderIcon(): string {
    if (this.gender === 'male') return '♂';
    if (this.gender === 'female') return '♀';
    return '';
  }

  /** 是否已完善个人资料 */
  isProfileComplete(): boolean {
    return this.bio.trim() !== '' && this.department.trim() !== ''
      && this.tastePreferences.length > 0;
  }

}

/**
 * 私信消息项
 */
export class MessageItem {
  id: string = '';
  fromUserId: string = '';
  toUserId: string = '';
  content: string = '';
  timestamp: number = 0;

  constructor(id: string, fromUserId: string, toUserId: string, content: string, timestamp: number) {
    this.id = id;
    this.fromUserId = fromUserId;
    this.toUserId = toUserId;
    this.content = content;
    this.timestamp = timestamp;
  }
}

/**
 * 会话列表项
 */
export class ConversationItem {
  peerId: string = '';
  peerName: string = '';
  peerAvatar: string = '';
  lastContent: string = '';
  lastTimestamp: number = 0;
  unreadCount: number = 0;

  constructor(peerId: string, peerName: string, peerAvatar: string, lastContent: string, lastTimestamp: number, unreadCount: number = 0) {
    this.peerId = peerId;
    this.peerName = peerName;
    this.peerAvatar = peerAvatar;
    this.lastContent = lastContent;
    this.lastTimestamp = lastTimestamp;
    this.unreadCount = unreadCount;
  }
}

// ── 通知消息模型 ──

/** 点赞通知：谁对哪个帖子/评论点了赞 */
export class LikeNotification {
  id: string = '';
  fromUserId: string = '';
  fromUserName: string = '';
  fromUserAvatar: string = '';
  /** 'post' 或 'review' */
  targetType: 'post' | 'review' = 'post';
  targetId: string = '';
  targetTitle: string = '';   // 帖子标题 或 评论摘要
  targetPostId: string = '';  // 如果是评论点赞，指向所属帖子 ID
  timestamp: number = 0;

  constructor(id: string, fromUserId: string, fromUserName: string, fromUserAvatar: string,
    targetType: 'post' | 'review', targetId: string, targetTitle: string,
    targetPostId: string, timestamp: number) {
    this.id = id;
    this.fromUserId = fromUserId;
    this.fromUserName = fromUserName;
    this.fromUserAvatar = fromUserAvatar;
    this.targetType = targetType;
    this.targetId = targetId;
    this.targetTitle = targetTitle;
    this.targetPostId = targetPostId;
    this.timestamp = timestamp;
  }
}

/** 关注通知：谁关注了自己 */
export class FollowNotification {
  id: string = '';
  fromUserId: string = '';
  fromUserName: string = '';
  fromUserAvatar: string = '';
  timestamp: number = 0;

  constructor(id: string, fromUserId: string, fromUserName: string,
    fromUserAvatar: string, timestamp: number) {
    this.id = id;
    this.fromUserId = fromUserId;
    this.fromUserName = fromUserName;
    this.fromUserAvatar = fromUserAvatar;
    this.timestamp = timestamp;
  }
}

/** 评论通知：谁对哪个帖子/评论发表了评论 */
export class CommentNotification {
  id: string = '';
  fromUserId: string = '';
  fromUserName: string = '';
  fromUserAvatar: string = '';
  /** 所在帖子 ID */
  targetPostId: string = '';
  targetPostTitle: string = '';
  /** 评论内容摘要 */
  contentPreview: string = '';
  /** 回复的评论 ID，空则表示对帖子直接评论 */
  replyToReviewId: string = '';
  replyToUserName: string = '';
  timestamp: number = 0;

  constructor(id: string, fromUserId: string, fromUserName: string, fromUserAvatar: string,
    targetPostId: string, targetPostTitle: string, contentPreview: string,
    replyToReviewId: string, replyToUserName: string, timestamp: number) {
    this.id = id;
    this.fromUserId = fromUserId;
    this.fromUserName = fromUserName;
    this.fromUserAvatar = fromUserAvatar;
    this.targetPostId = targetPostId;
    this.targetPostTitle = targetPostTitle;
    this.contentPreview = contentPreview;
    this.replyToReviewId = replyToReviewId;
    this.replyToUserName = replyToUserName;
    this.timestamp = timestamp;
  }
}

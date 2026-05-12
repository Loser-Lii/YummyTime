import { FoodPostClass, ReviewClass, UserClass, MessageItem, ConversationItem,
  LikeNotification, FollowNotification, CommentNotification } from '../model/FoodPostModel';
import { ShopMarkerClass } from '../model/ShopMarkerModel';
import { DatabaseHelper } from './DatabaseHelper';
import { relationalStore } from '@kit.ArkData';

class DBHelper {
  static toUser(row: relationalStore.ValuesBucket): UserClass {
    const u = new UserClass(
      row['id'] as string,
      row['userName'] as string,
      row['password'] as string,
      row['nickname'] as string
    );
    u.avatar = (row['avatar'] as string) || '';
    u.bio = (row['bio'] as string) || '';
    u.department = (row['department'] as string) || '';
    u.gender = (row['gender'] as string) || '';
    u.tastePreferences = JSON.parse((row['tastePreferences'] as string) || '[]') as string[];
    u.postCount = (row['postCount'] as number) || 0;
    u.likedCount = (row['likedCount'] as number) || 0;
    u.fanCount = (row['fanCount'] as number) || 0;
    u.followCount = (row['followCount'] as number) || 0;
    u.isFirstLogin = (row['isFirstLogin'] as number) === 1;
    u.deleted = (row['deleted'] as number) === 1;
    u.lastLoginTime = (row['lastLoginTime'] as number) || 0;
    return u;
  }

  static toPost(row: relationalStore.ValuesBucket): FoodPostClass {
    const post = new FoodPostClass(
      row['id'] as string,
      row['title'] as string,
      row['description'] as string,
      JSON.parse((row['imageSrc'] as string) || '[]')[0] || '',
      row['location'] as string,
      row['category'] as string,
      row['price'] as string,
      row['authorId'] as string,
      row['authorName'] as string,
      row['timestamp'] as number,
      JSON.parse((row['tags'] as string) || '[]') as string[],
      (row['latitude'] as number) || 0,
      (row['longitude'] as number) || 0
    );
    post.imageSrcs = JSON.parse((row['imageSrc'] as string) || '[]') as string[];
    post.rating = (row['rating'] as number) || 0;
    post.likes = (row['likes'] as number) || 0;
    post.authorAvatar = (row['authorAvatar'] as string) || '';
    post.locationAddress = (row['locationAddress'] as string) || '';
    return post;
  }

  static toReview(row: relationalStore.ValuesBucket): ReviewClass {
    return new ReviewClass(
      row['id'] as string,
      row['postId'] as string,
      row['userId'] as string,
      row['userName'] as string,
      row['rating'] as number,
      row['content'] as string,
      row['timestamp'] as number,
      (row['avatar'] as string) || '',
      (row['replyToReviewId'] as string) || '',
      (row['replyToUserName'] as string) || ''
    );
  }

  static postValues(id: string, title: string, description: string, imageSrc: string,
    location: string, category: string, price: string, rating: number,
    authorId: string, authorName: string, timestamp: number, tags: string[],
    latitude: number, longitude: number, locationAddress: string): relationalStore.ValuesBucket {
    const values: relationalStore.ValuesBucket = {};
    values['id'] = id;
    values['title'] = title;
    values['description'] = description;
    values['imageSrc'] = imageSrc;
    values['location'] = location;
    values['category'] = category;
    values['price'] = price;
    values['rating'] = rating;
    values['authorId'] = authorId;
    values['authorName'] = authorName;
    values['timestamp'] = timestamp;
    values['tags'] = JSON.stringify(tags);
    values['likes'] = 0;
    values['latitude'] = latitude;
    values['longitude'] = longitude;
    values['locationAddress'] = locationAddress;
    return values;
  }

  static reviewValues(id: string, postId: string, userId: string, userName: string,
    avatar: string, rating: number, content: string,
    timestamp: number, replyToReviewId: string = '', replyToUserName: string = ''): relationalStore.ValuesBucket {
    const values: relationalStore.ValuesBucket = {};
    values['id'] = id;
    values['postId'] = postId;
    values['userId'] = userId;
    values['userName'] = userName;
    values['avatar'] = avatar;
    values['rating'] = rating;
    values['content'] = content;
    values['timestamp'] = timestamp;
    values['likes'] = 0;
    values['replyToReviewId'] = replyToReviewId;
    values['replyToUserName'] = replyToUserName;
    return values;
  }

  static user(id: string, userName: string, password: string, nickname: string,
    isFirstLogin: boolean): relationalStore.ValuesBucket {
    const values: relationalStore.ValuesBucket = {};
    values['id'] = id;
    values['userName'] = userName;
    values['password'] = password;
    values['nickname'] = nickname;
    values['isFirstLogin'] = isFirstLogin ? 1 : 0;
    values['avatar'] = '';
    values['bio'] = '';
    values['department'] = '';
    values['gender'] = '';
    values['tastePreferences'] = '[]';
    values['postCount'] = 0;
    values['likedCount'] = 0;
    values['fanCount'] = 0;
    values['followCount'] = 0;
    return values;
  }
}

/**
 * 全局数据服务 — 基于 RDB (SQLite) 持久化
 */
class DataService {
  private static instance: DataService;
  /** 发布/编辑后挂起的新帖，供列表页 onPageShow 直接插入，跳过 DB 重查 */
  static pendingNewPost: FoodPostClass | null = null;
  /** 挂起更新帖 ID → 更新后数据，供列表页就地刷新 */
  static pendingUpdatedPost: FoodPostClass | null = null;
  /** 删帖后挂起的帖子 ID，供发现页 onPageShow 移除 */
  static pendingDeletedPostId: string | null = null;
  /** 当前用户已点赞的帖子 ID 集合（跨页面共享的点赞状态） */
  likedPostIds: Set<string> = new Set();
  /** 当前用户已点赞的评价 ID 集合 */
  reviewLikedIds: Set<string> = new Set();
  currentUser: UserClass | null = null;
  private postIdCounter: number = 1;
  private reviewIdCounter: number = 1;
  private userIdCounter: number = 1;
  private initialized: boolean = false;

  static getInstance(): DataService {
    if (!DataService.instance) {
      DataService.instance = new DataService();
    }
    return DataService.instance;
  }

  // ── 通知推送工具 ──
  private pushNotiToList(listKey: string, noti: object, totalKey: string): void {
    const raw: string = AppStorage.get<string>(listKey) ?? '[]';
    let list: object[];
    try {
      list = JSON.parse(raw) as object[];
    } catch (_) {
      list = [];
    }
    list.unshift(noti);
    AppStorage.setOrCreate(listKey, JSON.stringify(list));
    AppStorage.setOrCreate(totalKey, list.length);
    // 全局通知版本号递增，驱动 MainPage 消息 Tab 角标刷新
    AppStorage.setOrCreate('msg_noti_version', (AppStorage.get<number>('msg_noti_version') ?? 0) + 1);
  }

  /** 消费并清除挂起的新帖（发布后列表页直接插入头部） */
  consumePendingNewPost(): FoodPostClass | null {
    const p = DataService.pendingNewPost;
    DataService.pendingNewPost = null;
    return p;
  }

  /** 消费并清除挂起的更新帖（编辑后列表页就地替换） */
  consumePendingUpdatedPost(): FoodPostClass | null {
    const p = DataService.pendingUpdatedPost;
    DataService.pendingUpdatedPost = null;
    return p;
  }

  /** 消费并清除挂起的删帖 ID（发现页直接移除） */
  consumePendingDeletedPostId(): string | null {
    const id = DataService.pendingDeletedPostId;
    DataService.pendingDeletedPostId = null;
    return id;
  }

  /**
   * 异步初始化数据库并播种示例数据（由 EntryAbility 调用）
   */
  async init(): Promise<void> {
    if (this.initialized) {
      return;
    }
    // 确保全局通知版本号 AppStorage Key 存在，供 MainPage @StorageLink 绑定
    AppStorage.setOrCreate('msg_noti_version', 0);
    await DatabaseHelper.getStore();
    await this.restoreCounters();
    this.initialized = true;
  }

  /** 清空数据库并重新初始化（空库，无种子数据） */
  async resetDatabase(): Promise<void> {
    await DatabaseHelper.deleteDatabase();
    this.currentUser = null;
    this.userIdCounter = 1;
    this.postIdCounter = 1;
    this.reviewIdCounter = 1;
    this.initialized = false;
    // 直接重建空表 + 恢复计数器，不播种示例数据
    await DatabaseHelper.getStore();
    await this.restoreCounters();
    this.initialized = true;
  }

  // ── 初始化 ──

  private async restoreCounters(): Promise<void> {
    const users = await DatabaseHelper.queryAllUsersRaw();
    if (users.length > 0) {
      const maxUserId = Math.max(...users.map((u) => {
        const raw = u['id'] as string;
        return parseInt(raw.substring(1));
      }));
      this.userIdCounter = maxUserId + 1;
    }
    const posts = await DatabaseHelper.queryAllPosts();
    if (posts.length > 0) {
      const postIds = posts.map((p) => parseInt((p['id'] as string).substring(1)));
      this.postIdCounter = Math.max(...postIds) + 1;
    }
    const reviews = await DatabaseHelper.queryAllReviewsRaw();
    if (reviews.length > 0) {
      const reviewIds = reviews.map((r) => parseInt((r['id'] as string).substring(1)));
      this.reviewIdCounter = Math.max(...reviewIds) + 1;
    }
  }

  // ── 用户相关 ──

  async login(userName: string, password: string): Promise<UserClass | null> {
    if (!this.initialized) {
      await this.init();
    }
    const row = await DatabaseHelper.queryUserByCredentials(userName, password);
    if (row) {
      const user = DBHelper.toUser(row);
      // 已注销账号不允许登录
      if (user.deleted) {
        return null;
      }
      this.currentUser = user;
      // 记录最后登录时间
      const now = Date.now();
      DatabaseHelper.updateLastLoginTime(user.id, now);
      user.lastLoginTime = now;
      // 从 DB 加载点赞状态和统计数据
      await this.loadUserLikes();
      await this.loadUserReviewLikes();
      await this.refreshCurrentUserStats();
      return this.currentUser;
    }
    return null;
  }

  async register(userName: string, password: string): Promise<UserClass | null> {
    if (!this.initialized) {
      await this.init();
    }
    const existing = await DatabaseHelper.queryUserByName(userName);
    if (existing) {
      return null;
    }
    const id = 'u' + this.userIdCounter++;
    const nickname = UserClass.randomNickname();
    DatabaseHelper.insertUser(DBHelper.user(id, userName, password, nickname, true));
    return new UserClass(id, userName, password, nickname);
  }

  logout(): void {
    this.currentUser = null;
    this.likedPostIds.clear();
    this.reviewLikedIds.clear();
  }

  /** 从 DB 加载当前用户点赞过的帖子 ID */
  async loadUserLikes(): Promise<void> {
    if (!this.currentUser) return;
    const ids = await DatabaseHelper.queryUserLikedPostIds(this.currentUser.id);
    this.likedPostIds = new Set(ids);
  }

  /** 从 DB 加载当前用户点赞过的评价 ID */
  async loadUserReviewLikes(): Promise<void> {
    if (!this.currentUser) return;
    const ids = await DatabaseHelper.queryUserLikedReviewIds(this.currentUser.id);
    this.reviewLikedIds = new Set(ids);
  }

  /** 检查某个评价是否已被当前用户点赞 */
  isReviewLiked(reviewId: string): boolean {
    return this.reviewLikedIds.has(reviewId);
  }

  /**
   * 切换评价点赞状态（持久化到 DB），返回 { liked, likes }
   * 同时更新评价作者的获赞总数 + 发送点赞通知
   */
  async toggleReviewLike(reviewId: string, postId: string,
    reviewUserId: string, reviewContent: string,
    postTitle: string): Promise<LikeResult> {
    if (!this.currentUser) return new LikeResult(false, 0);
    const row = await DatabaseHelper.queryReviewById(reviewId);
    if (!row) return new LikeResult(false, 0);
    let likes: number = (row['likes'] as number) || 0;
    const wasLiked = this.reviewLikedIds.has(reviewId);

    if (wasLiked) {
      this.reviewLikedIds.delete(reviewId);
      likes = Math.max(0, likes - 1);
      await DatabaseHelper.deleteReviewLike(this.currentUser.id, reviewId);
    } else {
      this.reviewLikedIds.add(reviewId);
      likes = likes + 1;
      DatabaseHelper.insertReviewLike(this.currentUser.id, reviewId);
      // 写入点赞通知（发给评价作者，不给自己发）
      if (this.currentUser.id !== reviewUserId) {
        const notiId = 'ln_' + Date.now() + '_' + Math.random().toString(36).substring(2, 6);
        const noti = new LikeNotification(
          notiId,
          this.currentUser.id,
          this.currentUser.displayName(),
          this.currentUser.avatar || '',
          'review',
          reviewId,
          reviewContent.substring(0, 30),
          postId,
          Date.now()
        );
        this.pushNotiToList(`msg_like_list_${reviewUserId}`, noti,
          `msg_like_total_${reviewUserId}`);
      }
    }

    // 持久化评价点赞数
    await DatabaseHelper.updateReviewLikes(reviewId, likes);
    // 更新评价作者的获赞总数
    const authorLikedTotal = await DatabaseHelper.queryUserLikedCount(reviewUserId);
    DatabaseHelper.updateUser(reviewUserId, { likedCount: authorLikedTotal });
    // 如果作者是当前登录用户，同步内存
    if (this.currentUser.id === reviewUserId) {
      this.currentUser.likedCount = authorLikedTotal;
    }
    // 通知 MinePage 统计数据已变化
    AppStorage.setOrCreate('statsVersion', (AppStorage.get<number>('statsVersion') ?? 0) + 1);
    return new LikeResult(!wasLiked, likes);
  }

  /** 标记首次登录已完成 */
  markFirstLoginDone(): void {
    if (!this.currentUser) return;
    this.currentUser.isFirstLogin = false;
    DatabaseHelper.updateUser(this.currentUser.id, { isFirstLogin: 0 });
  }

  /** 从 users 表直接读取当前用户的发帖数、获赞数、粉丝数、关注数 */
  async refreshCurrentUserStats(): Promise<void> {
    if (!this.currentUser) return;
    const row = await DatabaseHelper.queryUserById(this.currentUser.id);
    if (!row) {
      console.warn('[DataService] refreshCurrentUserStats row is null for uid=%{public}s', this.currentUser.id);
      return;
    }
    this.currentUser.postCount = (row['postCount'] as number) || 0;
    this.currentUser.likedCount = (row['likedCount'] as number) || 0;
    this.currentUser.fanCount = (row['fanCount'] as number) || 0;
    this.currentUser.followCount = (row['followCount'] as number) || 0;
  }

  isLoggedIn(): boolean {
    return this.currentUser !== null;
  }

  /** 更新个人资料 */
  async updateProfile(nickname: string, avatar: string, bio: string,
    tastePreferences: string[], department: string, gender: string): Promise<void> {
    if (!this.currentUser) return;
    if (nickname.trim()) {
      this.currentUser.nickname = nickname.trim();
    }
    this.currentUser.avatar = avatar;
    this.currentUser.bio = bio;
    this.currentUser.tastePreferences = tastePreferences;
    this.currentUser.department = department;
    this.currentUser.gender = gender;
    DatabaseHelper.updateUser(this.currentUser.id, {
      nickname: this.currentUser.nickname,
      avatar: avatar,
      bio: bio,
      tastePreferences: JSON.stringify(tastePreferences),
      department: department,
      gender: gender
    });
  }

  // ── 账号管理 ──

  /** 注销当前账号（软删除），保留帖子/评论/点赞数据 */
  async deleteAccount(): Promise<void> {
    if (!this.currentUser) return;
    DatabaseHelper.markUserDeleted(this.currentUser.id);
    this.currentUser.deleted = true;
    this.logout();
  }

  /** 获取本地登录过的未注销账号列表（用于切换账号） */
  async getLocalAccounts(): Promise<UserClass[]> {
    const rows = await DatabaseHelper.queryRecentUsers(10);
    return rows.map((row) => DBHelper.toUser(row));
  }

  /** 切换账号：使用指定 userId 登录（密码已在 DB 中，直接恢复会话） */
  async switchToAccount(userId: string): Promise<UserClass | null> {
    if (!this.initialized) {
      await this.init();
    }
    const row = await DatabaseHelper.queryUserById(userId);
    if (!row) return null;
    const user = DBHelper.toUser(row);
    if (user.deleted) return null;

    this.currentUser = user;
    const now = Date.now();
    DatabaseHelper.updateLastLoginTime(user.id, now);
    user.lastLoginTime = now;
    await this.loadUserLikes();
    await this.loadUserReviewLikes();
    await this.refreshCurrentUserStats();
    return this.currentUser;
  }

  /** 判断用户是否已注销 */
  async isUserDeleted(userId: string): Promise<boolean> {
    const row = await DatabaseHelper.queryUserById(userId);
    if (!row) return true;
    return (row['deleted'] as number) === 1;
  }

  // ── 帖子 CRUD ──

  async getPosts(): Promise<FoodPostClass[]> {
    const rows = await DatabaseHelper.queryAllPosts();
    const posts = rows.map((row) => DBHelper.toPost(row));
    // 批量加载作者头像
    const authorIdSet = new Set<string>();
    posts.forEach((p: FoodPostClass) => authorIdSet.add(p.authorId));
    const authorIds: string[] = [];
    authorIdSet.forEach((id: string) => authorIds.push(id));
    const avatarMap = new Map<string, string>();
    for (const authorId of authorIds) {
      const userRow = await DatabaseHelper.queryUserById(authorId);
      if (userRow) {
        avatarMap.set(authorId, (userRow['avatar'] as string) || '');
      }
    }
    for (const post of posts) {
      post.authorAvatar = avatarMap.get(post.authorId) || '';
    }
    return posts;
  }

  /** 获取帖子并随机打乱顺序（模拟"换一批"效果） */
  async getShuffledPosts(): Promise<FoodPostClass[]> {
    const posts = await this.getPosts();
    for (let i: number = posts.length - 1; i > 0; i--) {
      const j: number = Math.floor(Math.random() * (i + 1));
      const tmp: FoodPostClass = posts[i];
      posts[i] = posts[j];
      posts[j] = tmp;
    }
    return posts;
  }

  async getPostById(id: string): Promise<FoodPostClass | undefined> {
    const row = await DatabaseHelper.queryPostById(id);
    if (!row) return undefined;
    const post = DBHelper.toPost(row);
    // 加载作者头像
    const userRow = await DatabaseHelper.queryUserById(post.authorId);
    if (userRow) {
      post.authorAvatar = (userRow['avatar'] as string) || '';
    }
    const reviewRows = await DatabaseHelper.queryReviewsByPostId(id);
    post.reviews = reviewRows.map((r) => DBHelper.toReview(r));
    // 为评价加载点赞数
    for (let i = 0; i < post.reviews.length; i++) {
      post.reviews[i].likes = (reviewRows[i]['likes'] as number) || 0;
    }
    // 为评价加载评价者头像
    const reviewerIds: string[] = [];
    const seen = new Set<string>();
    for (const rv of post.reviews) {
      if (!seen.has(rv.userId)) {
        seen.add(rv.userId);
        reviewerIds.push(rv.userId);
      }
    }
    for (const uid of reviewerIds) {
      const userRow = await DatabaseHelper.queryUserById(uid);
      if (userRow) {
        const av = (userRow['avatar'] as string) || '';
        for (const rv of post.reviews) {
          if (rv.userId === uid) {
            rv.avatar = av;
          }
        }
      }
    }
    return post;
  }

  addPost(title: string, description: string, imageSrcs: string[],
    location: string, category: string, price: string, rating: number,
    tags: string[], latitude: number = 0, longitude: number = 0,
    locationAddress: string = ''): FoodPostClass {
    const id = 'p' + this.postIdCounter++;
    const now = Date.now();
    const authorName = this.currentUser!.displayName();
    const imageJson = JSON.stringify(imageSrcs);
    const firstImage = imageSrcs.length > 0 ? imageSrcs[0] : '';
    DatabaseHelper.insertPost(DBHelper.postValues(id, title, description, imageJson,
      location, category, price, rating, this.currentUser!.id, authorName, now, tags,
      latitude, longitude, locationAddress));
    // 更新发帖数
    this.currentUser!.postCount++;
    DatabaseHelper.updateUser(this.currentUser!.id,
      { postCount: this.currentUser!.postCount });
    AppStorage.setOrCreate('statsVersion', (AppStorage.get<number>('statsVersion') ?? 0) + 1);
    const post = new FoodPostClass(id, title, description, firstImage, location, category, price,
      this.currentUser!.id, authorName, now, tags, latitude, longitude);
    post.rating = rating;
    post.locationAddress = locationAddress;
    post.imageSrcs = imageSrcs;
    DataService.pendingNewPost = post;
    return post;
  }

  async updatePost(postId: string, title: string, description: string,
    imageSrcs: string[], location: string, category: string,
    price: string, rating: number, tags: string[],
    latitude: number = 0, longitude: number = 0,
    locationAddress: string = ''): Promise<boolean> {
    const existing = await DatabaseHelper.queryPostById(postId);
    if (!existing) return false;

    const updateData: relationalStore.ValuesBucket = {};
    updateData['title'] = title;
    updateData['description'] = description;
    updateData['imageSrc'] = JSON.stringify(imageSrcs);
    updateData['location'] = location;
    updateData['category'] = category;
    updateData['price'] = price;
    updateData['rating'] = rating;
    updateData['tags'] = JSON.stringify(tags);
    updateData['latitude'] = latitude;
    updateData['longitude'] = longitude;
    updateData['locationAddress'] = locationAddress;
    DatabaseHelper.updatePost(postId, updateData);
    const updatedPost = DBHelper.toPost(existing);
    updatedPost.title = title;
    updatedPost.description = description;
    updatedPost.imageSrcs = imageSrcs;
    updatedPost.location = location;
    updatedPost.category = category;
    updatedPost.price = price;
    updatedPost.rating = rating;
    updatedPost.tags = tags;
    updatedPost.latitude = latitude;
    updatedPost.longitude = longitude;
    updatedPost.locationAddress = locationAddress;
    DataService.pendingUpdatedPost = updatedPost;
    return true;
  }

  async deletePost(postId: string): Promise<boolean> {
    const existing = await DatabaseHelper.queryPostById(postId);
    if (!existing) return false;
    if ((existing['authorId'] as string) !== this.currentUser!.id) return false;
    DatabaseHelper.deletePost(postId);
    DataService.pendingDeletedPostId = postId;
    this.likedPostIds.delete(postId);
    this.currentUser!.postCount = Math.max(0, this.currentUser!.postCount - 1);
    DatabaseHelper.updateUser(this.currentUser!.id,
      { postCount: this.currentUser!.postCount });
    const likedTotal = await DatabaseHelper.queryUserLikedCount(this.currentUser!.id);
    this.currentUser!.likedCount = likedTotal;
    DatabaseHelper.updateUser(this.currentUser!.id, { likedCount: likedTotal });
    return true;
  }

  async getMyPosts(): Promise<FoodPostClass[]> {
    if (!this.currentUser) return [];
    const rows = await DatabaseHelper.queryPostsByAuthor(this.currentUser.id);
    return rows.map((row) => DBHelper.toPost(row));
  }

  // ── 点赞（跨页面共享状态，持久化到 DB） ──

  isPostLiked(postId: string): boolean {
    return this.likedPostIds.has(postId);
  }

  async toggleLikePost(postId: string): Promise<LikeResult> {
    const row = await DatabaseHelper.queryPostById(postId);
    if (!row) {
      return new LikeResult(false, 0);
    }
    let likes: number = (row['likes'] as number) || 0;
    const wasLiked = this.likedPostIds.has(postId);

    if (wasLiked) {
      this.likedPostIds.delete(postId);
      likes = Math.max(0, likes - 1);
      if (this.currentUser) {
        await DatabaseHelper.deleteUserLike(this.currentUser.id, postId);
      }
    } else {
      this.likedPostIds.add(postId);
      likes = likes + 1;
      if (this.currentUser) {
        DatabaseHelper.insertUserLike(this.currentUser.id, postId);
      }
      const authorId = row['authorId'] as string;
      if (this.currentUser && this.currentUser.id !== authorId) {
        const notiId = 'ln_' + Date.now() + '_' + Math.random().toString(36).substring(2, 6);
        const noti = new LikeNotification(
          notiId,
          this.currentUser.id,
          this.currentUser.displayName(),
          this.currentUser.avatar || '',
          'post',
          postId,
          (row['title'] as string) || '',
          postId,
          Date.now()
        );
        this.pushNotiToList(`msg_like_list_${authorId}`, noti, `msg_like_total_${authorId}`);
      }
    }

    await DatabaseHelper.updatePostLikes(postId, likes);
    const authorId = row['authorId'] as string;
    const authorLikedTotal = await DatabaseHelper.queryUserLikedCount(authorId);
    DatabaseHelper.updateUser(authorId, { likedCount: authorLikedTotal });
    if (this.currentUser && this.currentUser.id === authorId) {
      this.currentUser.likedCount = authorLikedTotal;
    }
    AppStorage.setOrCreate('statsVersion', (AppStorage.get<number>('statsVersion') ?? 0) + 1);
    return new LikeResult(!wasLiked, likes);
  }

  // ── 评价 ──

  async addReview(postId: string, rating: number, content: string,
    replyToReviewId: string = '', replyToUserName: string = ''):
    Promise<ReviewClass | null> {
    if (!this.currentUser) return null;
    const existing = await DatabaseHelper.queryPostById(postId);
    if (!existing) return null;

    const id = 'r' + this.reviewIdCounter++;
    const now = Date.now();
    const displayName = this.currentUser.displayName();
    const avatar = this.currentUser.avatar || '';
    DatabaseHelper.insertReview(DBHelper.reviewValues(id, postId, this.currentUser.id,
      displayName, avatar, rating, content, now, replyToReviewId, replyToUserName));
    // 写入评论通知
    if (replyToReviewId !== '' && replyToUserName !== '') {
      const reviewRow = await DatabaseHelper.queryReviewById(replyToReviewId);
      if (reviewRow) {
        const repliedUserId = reviewRow['userId'] as string;
        // 回复评论：通知被回复者（不给自己发，且被回复者不是自己也不等于自己）
        if (this.currentUser.id !== repliedUserId) {
          const cNotiId = 'cn_' + Date.now() + '_' + Math.random().toString(36).substring(2, 6);
          const cNoti = new CommentNotification(
            cNotiId,
            this.currentUser.id,
            displayName,
            avatar,
            postId,
            (existing['title'] as string) || '',
            content,
            replyToReviewId,
            replyToUserName,
            now
          );
          this.pushNotiToList(`msg_comment_list_${repliedUserId}`, cNoti,
            `msg_comment_total_${repliedUserId}`);
        }
      }
    } else {
      const postAuthorId = existing['authorId'] as string;
      if (this.currentUser.id !== postAuthorId) {
        const cNotiId = 'cn_' + Date.now() + '_' + Math.random().toString(36).substring(2, 6);
        const cNoti = new CommentNotification(
          cNotiId,
          this.currentUser.id,
          displayName,
          avatar,
          postId,
          (existing['title'] as string) || '',
          content,
          '',
          '',
          now
        );
        this.pushNotiToList(`msg_comment_list_${postAuthorId}`, cNoti,
          `msg_comment_total_${postAuthorId}`);
      }
    }
    return new ReviewClass(id, postId, this.currentUser.id, displayName, rating, content, now, avatar,
      replyToReviewId, replyToUserName);
  }

  async deleteReview(postId: string, reviewId: string): Promise<boolean> {
    if (!this.currentUser) return false;
    const reviewRows = await DatabaseHelper.queryReviewsByPostId(postId);
    const found = reviewRows.find((r) => r['id'] === reviewId);
    if (!found) return false;
    if ((found['userId'] as string) !== this.currentUser.id) return false;
    DatabaseHelper.deleteReview(reviewId);
    return true;
  }

  async updateReviewRating(reviewId: string, newRating: number): Promise<boolean> {
    if (!this.currentUser) return false;
    const updates: relationalStore.ValuesBucket = {};
    updates['rating'] = newRating;
    DatabaseHelper.updateReview(reviewId, updates);
    return true;
  }

  getAverageRating(post: FoodPostClass): number {
    if (post.reviews.length === 0) return 0;
    const sum = post.reviews.reduce((acc, r) => acc + r.rating, 0);
    return Math.round((sum / post.reviews.length) * 10) / 10;
  }

  // ── 关注/取关 ──

  async isFollowing(targetUserId: string): Promise<boolean> {
    if (!this.currentUser) return false;
    const row = await DatabaseHelper.queryFollow(this.currentUser.id, targetUserId);
    return row !== null;
  }

  async isFollowedBy(targetUserId: string): Promise<boolean> {
    if (!this.currentUser) return false;
    const row = await DatabaseHelper.queryFollow(targetUserId, this.currentUser.id);
    return row !== null;
  }

  async followUser(targetUserId: string): Promise<boolean> {
    if (!this.currentUser || this.currentUser.id === targetUserId) return false;
    const existing = await DatabaseHelper.queryFollow(this.currentUser.id, targetUserId);
    if (existing) return false;
    const id = 'f' + Date.now() + '_' + Math.random().toString(36).substring(2, 6);
    const followData: relationalStore.ValuesBucket = {};
    followData['id'] = id;
    followData['followerId'] = this.currentUser.id;
    followData['followeeId'] = targetUserId;
    followData['timestamp'] = Date.now();
    DatabaseHelper.insertFollow(followData);
    const notiId = 'fn_' + Date.now() + '_' + Math.random().toString(36).substring(2, 6);
    const noti = new FollowNotification(
      notiId,
      this.currentUser.id,
      this.currentUser.displayName(),
      this.currentUser.avatar || '',
      Date.now()
    );
    this.pushNotiToList(`msg_follow_list_${targetUserId}`, noti,
      `msg_follow_total_${targetUserId}`);
    this.currentUser.followCount = await DatabaseHelper.queryFollowCount(this.currentUser.id);
    DatabaseHelper.updateUser(this.currentUser.id,
      { followCount: this.currentUser.followCount });
    const targetFanCount = await DatabaseHelper.queryFanCount(targetUserId);
    DatabaseHelper.updateUser(targetUserId, { fanCount: targetFanCount });
    AppStorage.setOrCreate('statsVersion', (AppStorage.get<number>('statsVersion') ?? 0) + 1);
    return true;
  }

  async unfollowUser(targetUserId: string): Promise<boolean> {
    if (!this.currentUser) return false;
    const existing = await DatabaseHelper.queryFollow(this.currentUser.id, targetUserId);
    if (!existing) return false;
    await DatabaseHelper.deleteFollow(this.currentUser.id, targetUserId);
    this.currentUser.followCount = Math.max(0, this.currentUser.followCount - 1);
    DatabaseHelper.updateUser(this.currentUser.id,
      { followCount: this.currentUser.followCount });
    const targetFanCount = await DatabaseHelper.queryFanCount(targetUserId);
    DatabaseHelper.updateUser(targetUserId, { fanCount: targetFanCount });
    AppStorage.setOrCreate('statsVersion', (AppStorage.get<number>('statsVersion') ?? 0) + 1);
    return true;
  }

  async getFansOfUser(userId: string): Promise<UserClass[]> {
    const fanIds: string[] = await DatabaseHelper.queryFansOfUser(userId);
    const fans: UserClass[] = [];
    for (const fid of fanIds) {
      const row = await DatabaseHelper.queryUserById(fid);
      if (row) {
        fans.push(DBHelper.toUser(row));
      }
    }
    return fans;
  }

  async getFolloweesOfUser(userId: string): Promise<UserClass[]> {
    const followeeIds: string[] = await DatabaseHelper.queryFolloweesOfUser(userId);
    const followees: UserClass[] = [];
    for (const fid of followeeIds) {
      const row = await DatabaseHelper.queryUserById(fid);
      if (row) {
        followees.push(DBHelper.toUser(row));
      }
    }
    return followees;
  }

  async isMutualFollow(targetUserId: string): Promise<boolean> {
    if (!this.currentUser) return false;
    const following = await this.isFollowing(targetUserId);
    const followedBy = await this.isFollowedBy(targetUserId);
    return following && followedBy;
  }

  // ── 私信消息 ──

  async sendMessage(toUserId: string, content: string): Promise<MessageItem | null> {
    if (!this.currentUser) return null;
    const msgId = 'msg_' + Date.now() + '_' + Math.random().toString(36).substring(2, 6);
    const now = Date.now();
    const msgData: relationalStore.ValuesBucket = {};
    msgData['id'] = msgId;
    msgData['fromUserId'] = this.currentUser.id;
    msgData['toUserId'] = toUserId;
    msgData['content'] = content;
    msgData['timestamp'] = now;
    await DatabaseHelper.insertMessage(msgData);
    // 更新接收方的未读计数
    const unreadKey = `msg_unread_${toUserId}_${this.currentUser.id}`;
    const oldUnread = AppStorage.get<number>(unreadKey) ?? 0;
    AppStorage.setOrCreate(unreadKey, oldUnread + 1);
    // 更新接收方会话总未读数
    const convBadgeKey = `msg_conv_badge_${toUserId}`;
    const oldBadge = AppStorage.get<number>(convBadgeKey) ?? 0;
    AppStorage.setOrCreate(convBadgeKey, oldBadge + 1);
    // 触发全局消息通知版本号递增，驱动 MessagePage 刷新
    AppStorage.setOrCreate('msg_noti_version', (AppStorage.get<number>('msg_noti_version') ?? 0) + 1);
    AppStorage.setOrCreate('messageVersion', (AppStorage.get<number>('messageVersion') ?? 0) + 1);
    return new MessageItem(msgId, this.currentUser.id, toUserId, content, now);
  }

  async getMessagesWith(userId: string): Promise<MessageItem[]> {
    if (!this.currentUser) return [];
    const rows = await DatabaseHelper.queryMessagesBetween(this.currentUser.id, userId);
    const result: MessageItem[] = [];
    for (const row of rows) {
      result.push(new MessageItem(
        row['id'] as string,
        row['fromUserId'] as string,
        row['toUserId'] as string,
        row['content'] as string,
        row['timestamp'] as number
      ));
    }
    return result;
  }

  async getConversations(): Promise<ConversationItem[]> {
    if (!this.currentUser) return [];
    const rows = await DatabaseHelper.queryConversations(this.currentUser.id);
    const list: ConversationItem[] = [];
    for (const row of rows) {
      const peerId = (row['fromUserId'] as string) === this.currentUser.id
        ? (row['toUserId'] as string) : (row['fromUserId'] as string);
      const userRow = await DatabaseHelper.queryUserById(peerId);
      const peerName = userRow ? ((userRow['nickname'] as string) || (userRow['userName'] as string) || '') : '';
      const peerAvatar = userRow ? ((userRow['avatar'] as string) || '') : '';
      // 从 AppStorage 读取未读数（由 sendMessage 写入）
      const unreadKey = `msg_unread_${this.currentUser.id}_${peerId}`;
      const unread = AppStorage.get<number>(unreadKey) ?? 0;
      list.push(new ConversationItem(
        peerId,
        peerName,
        peerAvatar,
        (row['content'] as string) || '',
        (row['timestamp'] as number) || 0,
        unread
      ));
    }
    return list;
  }

  /** 按用户名搜索会话 */
  async searchConversations(keyword: string): Promise<ConversationItem[]> {
    const all = await this.getConversations();
    if (keyword.trim() === '') return all;
    const kw = keyword.toLowerCase();
    return all.filter((c: ConversationItem) =>
      c.peerName.toLowerCase().includes(kw) ||
      c.lastContent.toLowerCase().includes(kw)
    );
  }

  async getPostsByUser(userId: string): Promise<FoodPostClass[]> {
    const rows = await DatabaseHelper.queryPostsByAuthor(userId);
    return rows.map((row) => DBHelper.toPost(row));
  }

  async getUserById(userId: string): Promise<UserClass | null> {
    const row = await DatabaseHelper.queryUserById(userId);
    if (!row) return null;
    return DBHelper.toUser(row);
  }

  // ── 搜索与筛选 ──

  async searchPosts(keyword: string): Promise<FoodPostClass[]> {
    const all = await this.getPosts();
    if (keyword.trim() === '') return all;
    const kw = keyword.toLowerCase();
    // 收集所有不重复的作者 ID，批量加载用户口味偏好
    const authorIds: string[] = [];
    const seen = new Set<string>();
    for (const p of all) {
      if (!seen.has(p.authorId)) {
        seen.add(p.authorId);
        authorIds.push(p.authorId);
      }
    }
    // 构建 authorId -> UserTasteInfo 映射
    const userTasteMap = new Map<string, UserTasteInfo>();
    for (const uid of authorIds) {
      const userRow = await DatabaseHelper.queryUserById(uid);
      if (userRow) {
        const tastes: string[] = JSON.parse((userRow['tastePreferences'] as string) || '[]');
        const nickname = (userRow['nickname'] as string) || '';
        const userName = (userRow['userName'] as string) || '';
        userTasteMap.set(uid, new UserTasteInfo(tastes, nickname || userName));
      }
    }
    return all.filter((p: FoodPostClass) =>
      // 标题
      p.title.toLowerCase().includes(kw) ||
      // 描述
      p.description.toLowerCase().includes(kw) ||
      // 店铺名称
      p.location.toLowerCase().includes(kw) ||
      // 帖子标签
      p.tags.some((t: string) => t.toLowerCase().includes(kw)) ||
      // 美食品类
      p.category.toLowerCase().includes(kw) ||
      // 用户名 / 昵称
      p.authorName.toLowerCase().includes(kw) ||
      (userTasteMap.has(p.authorId) && userTasteMap.get(p.authorId)!.displayName.toLowerCase().includes(kw)) ||
      // 口味偏好标签
      (userTasteMap.has(p.authorId) && userTasteMap.get(p.authorId)!.tastes.some((t: string) => t.toLowerCase().includes(kw)))
    );
  }

  async filterByCategory(category: string): Promise<FoodPostClass[]> {
    const all = await this.getPosts();
    if (category === '全部') return all;
    return all.filter((p: FoodPostClass) => p.category === category);
  }

  // ── 地图 ──

  async getMapPosts(minLikes: number): Promise<FoodPostClass[]> {
    const all = await this.getPosts();
    return all.filter((p: FoodPostClass) =>
      p.latitude !== 0 && p.longitude !== 0 && p.likes >= minLikes
    );
  }
}



/** 搜索时使用的用户口味信息缓存 */
class UserTasteInfo {
  tastes: string[];
  displayName: string;
  constructor(tastes: string[], displayName: string) {
    this.tastes = tastes;
    this.displayName = displayName;
  }
}

class LikeResult {
  liked: boolean;
  likes: number;
  constructor(liked: boolean, likes: number) {
    this.liked = liked;
    this.likes = likes;
  }
}

export default DataService.getInstance();

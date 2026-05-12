import { relationalStore } from '@kit.ArkData';

const DB_NAME = 'YummyTime.db';

const SQL_CREATE_USERS = `
  CREATE TABLE IF NOT EXISTS users (
    id          TEXT PRIMARY KEY,
    userName    TEXT NOT NULL UNIQUE,
    password    TEXT NOT NULL,
    nickname    TEXT NOT NULL DEFAULT '',
    avatar      TEXT NOT NULL DEFAULT '',
    bio         TEXT NOT NULL DEFAULT '',
    tastePreferences  TEXT NOT NULL DEFAULT '[]',
    department  TEXT NOT NULL DEFAULT '',
    gender      TEXT NOT NULL DEFAULT '',
    postCount   INTEGER NOT NULL DEFAULT 0,
    likedCount  INTEGER NOT NULL DEFAULT 0,
    fanCount    INTEGER NOT NULL DEFAULT 0,
    followCount INTEGER NOT NULL DEFAULT 0,
    isFirstLogin INTEGER NOT NULL DEFAULT 1
  )
`;

const SQL_CREATE_POSTS = `
  CREATE TABLE IF NOT EXISTS posts (
    id          TEXT PRIMARY KEY,
    title       TEXT NOT NULL,
    description TEXT NOT NULL,
    imageSrc    TEXT NOT NULL,
    location    TEXT NOT NULL,
    locationAddress TEXT NOT NULL DEFAULT '',
    latitude    REAL NOT NULL DEFAULT 0,
    longitude   REAL NOT NULL DEFAULT 0,
    category    TEXT NOT NULL,
    price       TEXT NOT NULL,
    rating      REAL NOT NULL DEFAULT 0,
    authorId    TEXT NOT NULL,
    authorName  TEXT NOT NULL,
    timestamp   INTEGER NOT NULL,
    tags        TEXT NOT NULL
  )
`;

const SQL_CREATE_REVIEWS = `
  CREATE TABLE IF NOT EXISTS reviews (
    id          TEXT PRIMARY KEY,
    postId      TEXT NOT NULL,
    userId      TEXT NOT NULL,
    userName    TEXT NOT NULL,
    rating      INTEGER NOT NULL,
    content     TEXT NOT NULL,
    timestamp   INTEGER NOT NULL,
    replyToReviewId TEXT NOT NULL DEFAULT '',
    replyToUserName TEXT NOT NULL DEFAULT ''
  )
`;

const SQL_CREATE_FOLLOWS = `
  CREATE TABLE IF NOT EXISTS follows (
    id          TEXT PRIMARY KEY,
    followerId  TEXT NOT NULL,
    followeeId  TEXT NOT NULL,
    timestamp   INTEGER NOT NULL
  )
`;

const SQL_CREATE_USER_LIKES = `
  CREATE TABLE IF NOT EXISTS user_likes (
    userId  TEXT NOT NULL,
    postId  TEXT NOT NULL,
    PRIMARY KEY (userId, postId)
  )
`;

const SQL_CREATE_REVIEW_LIKES = `
  CREATE TABLE IF NOT EXISTS review_likes (
    userId    TEXT NOT NULL,
    reviewId  TEXT NOT NULL,
    PRIMARY KEY (userId, reviewId)
  )
`;

const SQL_CREATE_MESSAGES = `
  CREATE TABLE IF NOT EXISTS messages (
    id          TEXT PRIMARY KEY,
    fromUserId  TEXT NOT NULL,
    toUserId    TEXT NOT NULL,
    content     TEXT NOT NULL,
    timestamp   INTEGER NOT NULL
  )
`;

/**
 * 数据库辅助类 —— 封装 RDB 建表与 CRUD 操作
 */
export class DatabaseHelper {
  private static store: relationalStore.RdbStore | null = null;
  private static ctx: Context | null = null;

  static setContext(context: Context): void {
    DatabaseHelper.ctx = context;
  }

  static async getStore(): Promise<relationalStore.RdbStore> {
    if (DatabaseHelper.store) {
      return DatabaseHelper.store;
    }
    if (!DatabaseHelper.ctx) {
      throw new Error('DatabaseHelper context not set');
    }

    const config: relationalStore.StoreConfig = {
      name: DB_NAME,
      securityLevel: relationalStore.SecurityLevel.S1
    };

    DatabaseHelper.store = await relationalStore.getRdbStore(DatabaseHelper.ctx!, config);
    DatabaseHelper.store.executeSql(SQL_CREATE_USERS);
    DatabaseHelper.store.executeSql(SQL_CREATE_POSTS);
    DatabaseHelper.store.executeSql(SQL_CREATE_REVIEWS);
    DatabaseHelper.store.executeSql(SQL_CREATE_FOLLOWS);
    DatabaseHelper.store.executeSql(SQL_CREATE_USER_LIKES);
    DatabaseHelper.store.executeSql(SQL_CREATE_REVIEW_LIKES);
    DatabaseHelper.store.executeSql(SQL_CREATE_MESSAGES);
    // 迁移：为旧表增加新列
    DatabaseHelper.migrateUsersTable();
    DatabaseHelper.migratePostsTable();
    DatabaseHelper.migrateReviewsTable();
    return DatabaseHelper.store;
  }

  /** 安全地为旧 users 表增加新列 */
  private static migrateUsersTable(): void {
    const store = DatabaseHelper.store!;
    const newCols = [
      "ALTER TABLE users ADD COLUMN nickname TEXT NOT NULL DEFAULT ''",
      "ALTER TABLE users ADD COLUMN bio TEXT NOT NULL DEFAULT ''",
      "ALTER TABLE users ADD COLUMN tastePreferences TEXT NOT NULL DEFAULT '[]'",
      "ALTER TABLE users ADD COLUMN department TEXT NOT NULL DEFAULT ''",
      "ALTER TABLE users ADD COLUMN gender TEXT NOT NULL DEFAULT ''",
      "ALTER TABLE users ADD COLUMN postCount INTEGER NOT NULL DEFAULT 0",
      "ALTER TABLE users ADD COLUMN likedCount INTEGER NOT NULL DEFAULT 0",
      "ALTER TABLE users ADD COLUMN fanCount INTEGER NOT NULL DEFAULT 0",
      "ALTER TABLE users ADD COLUMN followCount INTEGER NOT NULL DEFAULT 0",
      "ALTER TABLE users ADD COLUMN isFirstLogin INTEGER NOT NULL DEFAULT 1",
      "ALTER TABLE users ADD COLUMN deleted INTEGER NOT NULL DEFAULT 0",
      "ALTER TABLE users ADD COLUMN lastLoginTime INTEGER NOT NULL DEFAULT 0"
    ];
    for (const sql of newCols) {
      try {
        store.executeSql(sql);
      } catch (_) {
        // 列已存在则忽略
      }
    }
  }

  /** 安全地为旧 posts 表增加 rating、latitude、longitude 列 */
  private static migratePostsTable(): void {
    const store = DatabaseHelper.store!;
    const newCols = [
      "ALTER TABLE posts ADD COLUMN rating REAL NOT NULL DEFAULT 0",
      "ALTER TABLE posts ADD COLUMN latitude REAL NOT NULL DEFAULT 0",
      "ALTER TABLE posts ADD COLUMN longitude REAL NOT NULL DEFAULT 0",
      "ALTER TABLE posts ADD COLUMN likes INTEGER NOT NULL DEFAULT 0",
      "ALTER TABLE posts ADD COLUMN locationAddress TEXT NOT NULL DEFAULT ''"
    ];
    for (const sql of newCols) {
      try {
        store.executeSql(sql);
      } catch (_) {
        // 列已存在则忽略
      }
    }
  }

  /** 安全地为旧 reviews 表增加 avatar、likes、replyToReviewId、replyToUserName 列 */
  private static migrateReviewsTable(): void {
    const store = DatabaseHelper.store!;
    const newCols = [
      "ALTER TABLE reviews ADD COLUMN avatar TEXT NOT NULL DEFAULT ''",
      "ALTER TABLE reviews ADD COLUMN likes INTEGER NOT NULL DEFAULT 0",
      "ALTER TABLE reviews ADD COLUMN replyToReviewId TEXT NOT NULL DEFAULT ''",
      "ALTER TABLE reviews ADD COLUMN replyToUserName TEXT NOT NULL DEFAULT ''"
    ];
    for (const sql of newCols) {
      try {
        store.executeSql(sql);
      } catch (_) {
        // 列已存在则忽略
      }
    }
  }

  static getStoreSync(): relationalStore.RdbStore {
    if (!DatabaseHelper.store) {
      throw new Error('Database not initialized');
    }
    return DatabaseHelper.store;
  }

  /** 删除数据库文件，下次 getStore() 时将重建空库 */
  static async deleteDatabase(): Promise<void> {
    if (DatabaseHelper.store) {
      try {
        DatabaseHelper.store.close();
      } catch (_) {
      }
      DatabaseHelper.store = null;
    }
    if (!DatabaseHelper.ctx) {
      throw new Error('DatabaseHelper context not set');
    }
    await relationalStore.deleteRdbStore(DatabaseHelper.ctx, DB_NAME);
  }

  // ── 用户 ──

  static async queryUserByCredentials(userName: string, password: string):
    Promise<relationalStore.ValuesBucket | null> {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('users');
    predicates.equalTo('userName', userName).and().equalTo('password', password);
    const rs = await store.query(predicates);
    let result: relationalStore.ValuesBucket | null = null;
    if (rs.goToFirstRow()) {
      result = rowToBucket(rs, USER_COLS);
      console.info('[queryUserByCredentials] userName=%{public}s bucket keys=%{public}s postCount=%{public}d likedCount=%{public}d',
        userName, Object.keys(result as object).join(','), (result['postCount'] as number) ?? -1, (result['likedCount'] as number) ?? -1);
    }
    rs.close();
    return result;
  }

  static async queryUserByName(userName: string):
    Promise<relationalStore.ValuesBucket | null> {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('users');
    predicates.equalTo('userName', userName);
    const rs = await store.query(predicates);
    let result: relationalStore.ValuesBucket | null = null;
    if (rs.goToFirstRow()) {
      result = rowToBucket(rs, USER_COLS);
    }
    rs.close();
    return result;
  }

  static async queryUserById(userId: string):
    Promise<relationalStore.ValuesBucket | null> {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('users');
    predicates.equalTo('id', userId);
    const rs = await store.query(predicates);
    let result: relationalStore.ValuesBucket | null = null;
    if (rs.goToFirstRow()) {
      result = rowToBucket(rs, USER_COLS);
    }
    rs.close();
    return result;
  }

  static insertUser(user: relationalStore.ValuesBucket): void {
    DatabaseHelper.getStoreSync().insertSync('users', user);
  }

  static updateUser(userId: string, user: relationalStore.ValuesBucket): void {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('users');
    predicates.equalTo('id', userId);
    store.updateSync(user, predicates);
  }

  static async getUserCount(): Promise<number> {
    const store = DatabaseHelper.getStoreSync();
    const rs = await store.querySql('SELECT COUNT(*) AS cnt FROM users');
    let count = 0;
    if (rs.goToFirstRow()) {
      count = rs.getLong(rs.getColumnIndex('cnt'));
    }
    rs.close();
    return count;
  }

  // ── 帖子 ──

  static async queryAllPosts(): Promise<relationalStore.ValuesBucket[]> {
    const store = DatabaseHelper.getStoreSync();
    const results: relationalStore.ValuesBucket[] = [];
    const rs = await store.querySql('SELECT * FROM posts ORDER BY timestamp DESC');
    while (rs.goToNextRow()) {
      results.push(rowToBucket(rs, POST_COLS));
    }
    rs.close();
    return results;
  }

  static async queryPostById(id: string):
    Promise<relationalStore.ValuesBucket | null> {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('posts');
    predicates.equalTo('id', id);
    const rs = await store.query(predicates);
    let result: relationalStore.ValuesBucket | null = null;
    if (rs.goToFirstRow()) {
      result = rowToBucket(rs, POST_COLS);
    }
    rs.close();
    return result;
  }

  static async queryPostsByAuthor(authorId: string):
    Promise<relationalStore.ValuesBucket[]> {
    const store = DatabaseHelper.getStoreSync();
    const results: relationalStore.ValuesBucket[] = [];
    const predicates = new relationalStore.RdbPredicates('posts');
    predicates.equalTo('authorId', authorId).orderByDesc('timestamp');
    const rs = await store.query(predicates);
    while (rs.goToNextRow()) {
      results.push(rowToBucket(rs, POST_COLS));
    }
    rs.close();
    return results;
  }

  static insertPost(post: relationalStore.ValuesBucket): void {
    DatabaseHelper.getStoreSync().insertSync('posts', post);
  }

  static updatePost(id: string, post: relationalStore.ValuesBucket): void {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('posts');
    predicates.equalTo('id', id);
    store.updateSync(post, predicates);
  }

  /** 更新帖子点赞数 */
  static async updatePostLikes(id: string, likes: number): Promise<void> {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('posts');
    predicates.equalTo('id', id);
    const bucket: relationalStore.ValuesBucket = { 'likes': likes };
    await store.update(bucket, predicates);
  }

  static deletePost(id: string): void {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('posts');
    predicates.equalTo('id', id);
    store.deleteSync(predicates);
    const rp = new relationalStore.RdbPredicates('reviews');
    rp.equalTo('postId', id);
    store.deleteSync(rp);
    // 帖子删除后，关联的点赞记录一并清除
    const lp = new relationalStore.RdbPredicates('user_likes');
    lp.equalTo('postId', id);
    store.deleteSync(lp);
  }

  static async getPostCount(): Promise<number> {
    const store = DatabaseHelper.getStoreSync();
    const rs = await store.querySql('SELECT COUNT(*) AS cnt FROM posts');
    let count = 0;
    if (rs.goToFirstRow()) {
      count = rs.getLong(rs.getColumnIndex('cnt'));
    }
    rs.close();
    return count;
  }

  // ── 评价 ──

  static async queryReviewsByPostId(postId: string):
    Promise<relationalStore.ValuesBucket[]> {
    const store = DatabaseHelper.getStoreSync();
    const results: relationalStore.ValuesBucket[] = [];
    const predicates = new relationalStore.RdbPredicates('reviews');
    predicates.equalTo('postId', postId).orderByDesc('timestamp');
    const rs = await store.query(predicates);
    while (rs.goToNextRow()) {
      results.push(rowToBucket(rs, REVIEW_COLS));
    }
    rs.close();
    return results;
  }

  static insertReview(review: relationalStore.ValuesBucket): void {
    DatabaseHelper.getStoreSync().insertSync('reviews', review);
  }

  static deleteReview(reviewId: string): void {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('reviews');
    predicates.equalTo('id', reviewId);
    store.deleteSync(predicates);
  }

  static updateReview(reviewId: string, updates: relationalStore.ValuesBucket): void {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('reviews');
    predicates.equalTo('id', reviewId);
    store.updateSync(updates, predicates);
  }

  static async getReviewCount(): Promise<number> {
    const store = DatabaseHelper.getStoreSync();
    const rs = await store.querySql('SELECT COUNT(*) AS cnt FROM reviews');
    let count = 0;
    if (rs.goToFirstRow()) {
      count = rs.getLong(rs.getColumnIndex('cnt'));
    }
    rs.close();
    return count;
  }

  // ── 关注 ──

  /** 检查 followerId 是否已关注 followeeId */
  static async queryFollow(followerId: string, followeeId: string):
    Promise<relationalStore.ValuesBucket | null> {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('follows');
    predicates.equalTo('followerId', followerId).and().equalTo('followeeId', followeeId);
    const rs = await store.query(predicates);
    let result: relationalStore.ValuesBucket | null = null;
    if (rs.goToFirstRow()) {
      result = rowToBucket(rs, FOLLOW_COLS);
    }
    rs.close();
    return result;
  }

  /** 获取某用户的粉丝数（被多少人关注） */
  static async queryFanCount(userId: string): Promise<number> {
    const store = DatabaseHelper.getStoreSync();
    const rs = await store.querySql(
      'SELECT COUNT(*) AS cnt FROM follows WHERE followeeId = ?', [userId]);
    let count = 0;
    if (rs.goToFirstRow()) {
      count = rs.getLong(rs.getColumnIndex('cnt'));
    }
    rs.close();
    return count;
  }

  /** 获取某用户的关注数（关注了多少人） */
  static async queryFollowCount(userId: string): Promise<number> {
    const store = DatabaseHelper.getStoreSync();
    const rs = await store.querySql(
      'SELECT COUNT(*) AS cnt FROM follows WHERE followerId = ?', [userId]);
    let count = 0;
    if (rs.goToFirstRow()) {
      count = rs.getLong(rs.getColumnIndex('cnt'));
    }
    rs.close();
    return count;
  }

  /** 获取当前用户的全部粉丝 ID 列表 */
  static async queryFansOfUser(userId: string): Promise<string[]> {
    const store = DatabaseHelper.getStoreSync();
    const rs = await store.querySql(
      'SELECT followerId FROM follows WHERE followeeId = ?', [userId]);
    const ids: string[] = [];
    while (rs.goToNextRow()) {
      ids.push(rs.getString(rs.getColumnIndex('followerId')));
    }
    rs.close();
    return ids;
  }

  /** 获取当前用户关注的全部用户 ID 列表 */
  static async queryFolloweesOfUser(userId: string): Promise<string[]> {
    const store = DatabaseHelper.getStoreSync();
    const rs = await store.querySql(
      'SELECT followeeId FROM follows WHERE followerId = ?', [userId]);
    const ids: string[] = [];
    while (rs.goToNextRow()) {
      ids.push(rs.getString(rs.getColumnIndex('followeeId')));
    }
    rs.close();
    return ids;
  }

  /** 添加关注关系 */
  static insertFollow(follow: relationalStore.ValuesBucket): void {
    DatabaseHelper.getStoreSync().insertSync('follows', follow);
  }

  /** 删除关注关系 */
  static async deleteFollow(followerId: string, followeeId: string): Promise<void> {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('follows');
    predicates.equalTo('followerId', followerId).and().equalTo('followeeId', followeeId);
    await store.delete(predicates);
  }

  /** 获取用户的发帖总数 */
  static async queryUserPostCount(userId: string): Promise<number> {
    const store = DatabaseHelper.getStoreSync();
    const rs = await store.querySql(
      'SELECT COUNT(*) AS cnt FROM posts WHERE authorId = ?', [userId]);
    let count = 0;
    if (rs.goToFirstRow()) {
      count = rs.getLong(rs.getColumnIndex('cnt'));
    }
    rs.close();
    return count;
  }

  /** 获取用户所有获赞总数（帖子 + 评论） */
  static async queryUserLikedCount(userId: string): Promise<number> {
    const store = DatabaseHelper.getStoreSync();
    const rs = await store.querySql(
      `SELECT COALESCE(
        (SELECT COALESCE(SUM(likes), 0) FROM posts WHERE authorId = ?) +
        (SELECT COALESCE(SUM(likes), 0) FROM reviews WHERE userId = ?), 0
      ) AS total`, [userId, userId]);
    let total = 0;
    if (rs.goToFirstRow()) {
      total = rs.getLong(rs.getColumnIndex('total'));
    }
    rs.close();
    return total;
  }

  // ── 用户点赞关系（持久化点赞状态） ──

  /** 获取用户点赞过的所有帖子 ID */
  static async queryUserLikedPostIds(userId: string): Promise<string[]> {
    const store = DatabaseHelper.getStoreSync();
    const rs = await store.querySql(
      'SELECT postId FROM user_likes WHERE userId = ?', [userId]);
    const ids: string[] = [];
    while (rs.goToNextRow()) {
      ids.push(rs.getString(0));
    }
    rs.close();
    return ids;
  }

  /** 记录用户点赞 */
  static insertUserLike(userId: string, postId: string): void {
    const store = DatabaseHelper.getStoreSync();
    const bucket: relationalStore.ValuesBucket = { userId: userId, postId: postId };
    store.insertSync('user_likes', bucket);
  }

  /** 删除用户点赞记录 */
  static async deleteUserLike(userId: string, postId: string): Promise<void> {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('user_likes');
    predicates.equalTo('userId', userId).and().equalTo('postId', postId);
    await store.delete(predicates);
  }

  // ── 评价点赞 ──

  /** 查询当前用户已点赞的评价 ID 列表 */
  static async queryUserLikedReviewIds(userId: string): Promise<string[]> {
    const store = DatabaseHelper.getStoreSync();
    const ids: string[] = [];
    const predicates = new relationalStore.RdbPredicates('review_likes');
    predicates.equalTo('userId', userId);
    const rs = await store.query(predicates);
    while (rs.goToNextRow()) {
      ids.push(rs.getString(rs.getColumnIndex('reviewId')));
    }
    rs.close();
    return ids;
  }

  /** 记录用户点赞评价 */
  static insertReviewLike(userId: string, reviewId: string): void {
    const store = DatabaseHelper.getStoreSync();
    const bucket: relationalStore.ValuesBucket = { userId: userId, reviewId: reviewId };
    store.insertSync('review_likes', bucket);
  }

  /** 删除用户评价点赞记录 */
  static async deleteReviewLike(userId: string, reviewId: string): Promise<void> {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('review_likes');
    predicates.equalTo('userId', userId).and().equalTo('reviewId', reviewId);
    await store.delete(predicates);
  }

  /** 更新评价的点赞数 */
  static async updateReviewLikes(reviewId: string, likes: number): Promise<void> {
    const store = DatabaseHelper.getStoreSync();
    const bucket: relationalStore.ValuesBucket = { 'likes': likes };
    const predicates = new relationalStore.RdbPredicates('reviews');
    predicates.equalTo('id', reviewId);
    await store.update(bucket, predicates);
  }

  /** 查询单条评价 */
  static async queryReviewById(reviewId: string): Promise<relationalStore.ValuesBucket | null> {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('reviews');
    predicates.equalTo('id', reviewId);
    const rs = await store.query(predicates);
    if (rs.goToFirstRow()) {
      const result = rowToBucket(rs, REVIEW_COLS);
      rs.close();
      return result;
    }
    rs.close();
    return null;
  }

  // ── 私信消息 ──

  /** 插入一条私信 */
  static insertMessage(msg: relationalStore.ValuesBucket): void {
    DatabaseHelper.getStoreSync().insertSync('messages', msg);
  }

  /** 获取两个用户之间的聊天记录（按时间正序） */
  static async queryMessagesBetween(userId1: string, userId2: string):
    Promise<relationalStore.ValuesBucket[]> {
    const store = DatabaseHelper.getStoreSync();
    const sql = `SELECT * FROM messages 
      WHERE (fromUserId = ? AND toUserId = ?) OR (fromUserId = ? AND toUserId = ?) 
      ORDER BY timestamp ASC`;
    const rs = await store.querySql(sql, [userId1, userId2, userId2, userId1]);
    const results: relationalStore.ValuesBucket[] = [];
    while (rs.goToNextRow()) {
      const msg: relationalStore.ValuesBucket = {};
      msg['id'] = rs.getString(rs.getColumnIndex('id'));
      msg['fromUserId'] = rs.getString(rs.getColumnIndex('fromUserId'));
      msg['toUserId'] = rs.getString(rs.getColumnIndex('toUserId'));
      msg['content'] = rs.getString(rs.getColumnIndex('content'));
      msg['timestamp'] = rs.getLong(rs.getColumnIndex('timestamp'));
      results.push(msg);
    }
    rs.close();
    return results;
  }

  /** 获取当前用户的所有私信会话列表（每个会话取最后一条消息） */
  static async queryConversations(userId: string): Promise<relationalStore.ValuesBucket[]> {
    const store = DatabaseHelper.getStoreSync();
    const sql = `SELECT m.* FROM messages m
      INNER JOIN (
        SELECT MAX(timestamp) AS max_ts,
          CASE WHEN fromUserId = ? THEN toUserId ELSE fromUserId END AS peerId
        FROM messages
        WHERE fromUserId = ? OR toUserId = ?
        GROUP BY peerId
      ) latest ON m.timestamp = latest.max_ts
        AND ((m.fromUserId = ? AND m.toUserId = latest.peerId) 
          OR (m.toUserId = ? AND m.fromUserId = latest.peerId))
      ORDER BY m.timestamp DESC`;
    const rs = await store.querySql(sql, [userId, userId, userId, userId, userId]);
    const results: relationalStore.ValuesBucket[] = [];
    while (rs.goToNextRow()) {
      const msg: relationalStore.ValuesBucket = {};
      msg['id'] = rs.getString(rs.getColumnIndex('id'));
      msg['fromUserId'] = rs.getString(rs.getColumnIndex('fromUserId'));
      msg['toUserId'] = rs.getString(rs.getColumnIndex('toUserId'));
      msg['content'] = rs.getString(rs.getColumnIndex('content'));
      msg['timestamp'] = rs.getLong(rs.getColumnIndex('timestamp'));
      results.push(msg);
    }
    rs.close();
    return results;
  }

  // ── 账号注销/切换 ──

  /** 标记用户为已注销（软删除），保留帖子、评论、点赞数据 */
  static markUserDeleted(userId: string): void {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('users');
    predicates.equalTo('id', userId);
    store.updateSync({ deleted: 1 } as relationalStore.ValuesBucket, predicates);
  }

  /** 更新用户最后登录时间 */
  static updateLastLoginTime(userId: string, time: number): void {
    const store = DatabaseHelper.getStoreSync();
    const predicates = new relationalStore.RdbPredicates('users');
    predicates.equalTo('id', userId);
    store.updateSync({ lastLoginTime: time } as relationalStore.ValuesBucket, predicates);
  }

  /** 获取最近登录过的未注销用户列表（用于切换账号） */
  static async queryRecentUsers(limit: number = 10): Promise<relationalStore.ValuesBucket[]> {
    const store = DatabaseHelper.getStoreSync();
    const results: relationalStore.ValuesBucket[] = [];
    const rs = await store.querySql(
      'SELECT * FROM users WHERE deleted = 0 AND lastLoginTime > 0 ORDER BY lastLoginTime DESC LIMIT ?',
      [limit]
    );
    while (rs.goToNextRow()) {
      results.push(rowToBucket(rs, USER_COLS));
    }
    rs.close();
    return results;
  }

  // ── 批量查询（计数器恢复用） ──

  static async queryAllUsersRaw(): Promise<relationalStore.ValuesBucket[]> {
    const store = DatabaseHelper.getStoreSync();
    const results: relationalStore.ValuesBucket[] = [];
    const rs = await store.querySql('SELECT * FROM users');
    while (rs.goToNextRow()) {
      results.push(rowToBucket(rs, USER_COLS));
    }
    rs.close();
    return results;
  }

  static async queryAllReviewsRaw(): Promise<relationalStore.ValuesBucket[]> {
    const store = DatabaseHelper.getStoreSync();
    const results: relationalStore.ValuesBucket[] = [];
    const rs = await store.querySql('SELECT * FROM reviews');
    while (rs.goToNextRow()) {
      results.push(rowToBucket(rs, REVIEW_COLS));
    }
    rs.close();
    return results;
  }
}

// ── 列名常量 ──
const USER_COLS = ['id', 'userName', 'password', 'nickname', 'avatar', 'bio',
  'tastePreferences', 'department', 'gender', 'postCount', 'likedCount', 'fanCount', 'followCount', 'isFirstLogin', 'deleted', 'lastLoginTime'];
const POST_COLS = ['id', 'title', 'description', 'imageSrc', 'location', 'locationAddress', 'latitude', 'longitude',
  'category', 'price', 'rating', 'authorId', 'authorName', 'timestamp', 'tags', 'likes'];
const REVIEW_COLS = ['id', 'postId', 'userId', 'userName', 'avatar', 'rating', 'content', 'timestamp', 'likes', 'replyToReviewId', 'replyToUserName'];
const FOLLOW_COLS = ['id', 'followerId', 'followeeId', 'timestamp'];

// ── 工具函数 ──
function rowToBucket(rs: relationalStore.ResultSet, cols: string[]): relationalStore.ValuesBucket {
  const bucket: relationalStore.ValuesBucket = {};
  const intCols = new Set<string>(['timestamp', 'postCount', 'likedCount', 'fanCount', 'followCount', 'isFirstLogin', 'deleted', 'lastLoginTime', 'likes']);
  const realCols = new Set<string>(['rating', 'latitude', 'longitude']);
  for (const col of cols) {
    const idx = rs.getColumnIndex(col);
    if (intCols.has(col)) {
      bucket[col] = rs.getLong(idx);
      // 调试：追踪 postCount / likedCount 等统计字段的原始值
      if (col === 'postCount' || col === 'likedCount' || col === 'fanCount' || col === 'followCount') {
        console.info('[rowToBucket] col=%{public}s idx=%{public}d raw=%{public}d',
          col, idx, bucket[col] as number);
      }
    } else if (realCols.has(col)) {
      bucket[col] = rs.getDouble(idx);
    } else {
      bucket[col] = rs.getString(idx);
    }
  }
  return bucket;
}

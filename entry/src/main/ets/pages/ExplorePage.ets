import { router } from '@kit.ArkUI';
import { FoodPostClass } from '../model/FoodPostModel';
import DataService from '../services/DataService';

@Component
export default struct ExplorePage {
  /** 由 MainPage onPageShow 驱动，变化时触发同步 */
  @Consume('pageRefreshToken') @Watch('onPageShowSync') refreshToken: number = 0;
  @State searchKeyword: string = '';
  @State selectedCategory: string = '全部';
  @State foodPosts: FoodPostClass[] = [];
  @State likedPostIds: Set<string> = new Set(); // 当前用户已点赞的帖子 ID
  @State isRefreshing: boolean = false;
  @State resultCount: number = 0; // 搜索结果数量提示
  private categories: string[] = ['全部', '正餐', '小吃', '饮品', '甜品', '夜宵'];
  private isFirstAppear: boolean = true;
  private searchDebounceTimer: number = -1;

  aboutToAppear(): void {
    // 从 DataService 同步点赞状态
    this.likedPostIds = new Set(DataService.likedPostIds);
    this.refreshPosts();
  }

  /**
   * @Watch 回调 — 每次 MainPage.onPageShow 触发。
   * 注意：@Watch 回调不能使用 async/await（框架不支持），
   * 点赞数变更通过同步比对 likedPostIds 直接计算 ±1。
   */
  onPageShowSync(): void {
    if (this.isFirstAppear) {
      this.isFirstAppear = false;
      return;
    }
    // 保存旧的点赞状态用于对比
    const oldLikedIds: Set<string> = new Set(this.likedPostIds);
    // 同步点赞状态
    this.likedPostIds = new Set(DataService.likedPostIds);

    // 对点赞状态变化的帖子，直接同步调整点赞数（±1）
    let likeChanged: boolean = false;
    for (const post of this.foodPosts) {
      const wasLiked: boolean = oldLikedIds.has(post.id);
      const isLiked: boolean = this.likedPostIds.has(post.id);
      if (wasLiked !== isLiked) {
        likeChanged = true;
        post.likes = wasLiked ? Math.max(0, post.likes - 1) : post.likes + 1;
      }
    }
    if (likeChanged) {
      // 触发 ForEach 重渲染
      this.foodPosts = [...this.foodPosts];
    }

    // 检查是否有待处理的删帖（从 MinePage 删除后，发现页即时移除）
    const deletedId: string | null = DataService.consumePendingDeletedPostId();
    if (deletedId) {
      this.foodPosts = this.foodPosts.filter((p: FoodPostClass) => p.id !== deletedId);
      return;
    }

    // 检查是否有待处理的新帖/改帖
    const newPost: FoodPostClass | null = DataService.consumePendingNewPost();
    if (newPost) {
      this.foodPosts = [newPost, ...this.foodPosts];
      return;
    }
    const updatedPost: FoodPostClass | null = DataService.consumePendingUpdatedPost();
    if (updatedPost) {
      this.foodPosts = this.foodPosts.map((p: FoodPostClass) => p.id === updatedPost.id ? updatedPost : p);
      return;
    }
  }

  async refreshPosts(): Promise<void> {
    this.foodPosts = await DataService.getPosts();
    this.resultCount = this.foodPosts.length;
  }

  /** 下拉刷新：重新打乱所有帖子，模拟"换一批"效果 */
  async handleRefresh(): Promise<void> {
    this.isRefreshing = true;
    try {
      // 清空搜索/分类，展示全部帖子
      this.selectedCategory = '全部';
      this.searchKeyword = '';
      this.resultCount = 0;
      // 重新加载并随机打乱
      this.foodPosts = await DataService.getShuffledPosts();
      this.resultCount = this.foodPosts.length;
    } finally {
      this.isRefreshing = false;
    }
  }

  async onSearch(): Promise<void> {
    if (this.searchKeyword.trim() !== '') {
      this.foodPosts = await DataService.searchPosts(this.searchKeyword.trim());
      this.resultCount = this.foodPosts.length;
    } else {
      this.selectedCategory = '全部';
      this.resultCount = 0;
      this.foodPosts = await DataService.getPosts();
      this.resultCount = this.foodPosts.length;
    }
  }

  async onCategoryTap(category: string): Promise<void> {
    this.selectedCategory = category;
    this.searchKeyword = '';
    this.resultCount = 0;
    this.foodPosts = await DataService.filterByCategory(category);
    this.resultCount = this.foodPosts.length;
  }

  /** 获取头像资源：优先使用作者真实头像，否则用默认图标 */
  getAvatarSrc(post: FoodPostClass): ResourceStr {
    return post.authorAvatar ? post.authorAvatar : $r('app.media.account');
  }

  /**
   * 切换点赞状态（持久化到 DB，跨页面同步）。
   * DataService 是点赞状态的唯一真实来源（SSOT），
   * 页面只负责从它同步，不自行维护 Set 增删。
   */
  async toggleLike(post: FoodPostClass): Promise<void> {
    const result = await DataService.toggleLikePost(post.id);
    // 从 DataService 同步，避免本地状态与全局状态漂移
    this.likedPostIds = new Set(DataService.likedPostIds);
    post.likes = result.likes;
    // ForEach 依赖数组引用变化触发重渲染
    this.foodPosts = [...this.foodPosts];
  }
  getCardImageHeight(post: FoodPostClass): number {
    const seed: number = post.id.split('').reduce((acc: number, c: string) => acc + c.charCodeAt(0), 0);
    return 140 + (seed % 5) * 24;
  }

  build() {
    Column() {
      // 搜索栏
      Row() {
        Image($r('app.media.search'))
          .width('20vp')
          .height('20vp')
          .margin({ left: '12vp' })
        TextInput({ placeholder: '搜标题/用户/口味/品类/店铺...' })
          .height('40vp')
          .layoutWeight(1)
          .backgroundColor(Color.Transparent)
          .fontSize('14fp')
          .placeholderColor('#99182431')
          .onChange((value: string) => {
            this.searchKeyword = value;
            // 输入为空时立刻恢复全部内容
            if (value === '') {
              this.selectedCategory = '全部';
              this.resultCount = 0;
              this.refreshPosts();
              return;
            }
            // 实时搜索防抖：300ms 内无新输入则自动搜索
            if (this.searchDebounceTimer !== -1) {
              clearTimeout(this.searchDebounceTimer);
            }
            this.searchDebounceTimer = setTimeout(() => {
              this.onSearch();
            }, 300);
          })
          .onSubmit(() => {
            // 清除防抖定时器，立即搜索
            if (this.searchDebounceTimer !== -1) {
              clearTimeout(this.searchDebounceTimer);
              this.searchDebounceTimer = -1;
            }
            this.onSearch();
          })
        if (this.searchKeyword !== '') {
          Image($r('sys.media.ohos_ic_public_cancel'))
            .width('18vp')
            .height('18vp')
            .margin({ right: '10vp' })
            .fillColor('#99182431')
            .onClick(() => {
              this.searchKeyword = '';
              this.selectedCategory = '全部';
              this.resultCount = 0;
              this.refreshPosts();
            })
        }
      }
      .width('90%')
      .height('36vp')
      .backgroundColor(Color.White)
      .borderRadius('22vp')
      .border({ width: '1vp', color: '#EB7142' })
      .margin({ left: '16vp', right: '16vp', bottom: '8vp', top: '12vp' })

      // 搜索结果计数
      if (this.searchKeyword.trim() !== '') {
        Text(`找到 ${this.foodPosts.length} 条结果`)
          .fontSize('11fp')
          .fontColor('#99182431')
          .padding({ left: '16vp', right: '16vp', bottom: '6vp' })
      }

      // 分类筛选
      Scroll() {
        Row({ space: '8vp' }) {
          ForEach(this.categories, (category: string) => {
            Text(category)
              .fontSize('13fp')
              .fontWeight(FontWeight.Medium)
              .padding({ left: '16vp', right: '16vp', top: '6vp', bottom: '6vp' })
              .borderRadius('16vp')
              .fontColor(this.selectedCategory === category ? '#EB7142' : '#182431')
              .backgroundColor(this.selectedCategory === category ? '#FFEEEC' : '#FFFFFF')
              .border({ width: '1vp', color: this.selectedCategory === category ? '#EB7142' : Color.Transparent })
              .shadow({ radius: 6, color: '#1A000000', offsetX: 0, offsetY: 2 })
              .focusable(false)
              .onClick(() => {
                this.onCategoryTap(category);
              })
          })
        }
        .padding({ left: '16vp', right: '16vp' })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .height('40vp')
      .margin({ bottom: '8vp' })

      // 瀑布流内容区（支持下拉刷新换一批）
      if (this.foodPosts.length === 0) {
        Column() {
          Image($r('app.media.nodata'))
            .width('80vp')
            .height('80vp')
            .opacity(0.4)
          Text('暂无相关美食信息')
            .fontSize('14fp')
            .fontColor('#99182431')
            .margin({ top: '12vp' })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Refresh({ refreshing: $$this.isRefreshing }) {
          WaterFlow() {
            ForEach(this.foodPosts, (post: FoodPostClass) => {
              FlowItem() {
                this.WaterfallCard(post)
              }
              .onClick(() => {
                router.pushUrl({
                  url: 'pages/PostDetailPage',
                  params: { postId: post.id }
                });
              })
            }, (post: FoodPostClass) => post.id)
          }
          .columnsTemplate('1fr 1fr')
          .columnsGap('8vp')
          .rowsGap('8vp')
          .padding({ left: '12vp', right: '12vp', top: '4vp', bottom: '8vp' })
          .scrollBar(BarState.Off)
        }
        .onRefreshing(() => {
          this.handleRefresh();
        })
        .layoutWeight(1)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFF9F2')
  }

  /** 小红书风格瀑布流卡片 */
  @Builder
  WaterfallCard(post: FoodPostClass) {
    Column() {
      // 图片（高度随机变化）
      Image(post.imageSrc)
        .width('100%')
        .height(this.getCardImageHeight(post))
        .objectFit(ImageFit.Cover)
        .borderRadius({ topLeft: '10vp', topRight: '10vp' })

      // 标题
      Text(post.title)
        .fontSize('13fp')
        .fontWeight(500)
        .fontColor('#222222')
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .padding({ left: '10vp', right: '10vp', top: '8vp', bottom: '4vp' })

      // 底部：头像 + 昵称 | ❤️点赞
      Row() {
        Row({ space: '4vp' }) {
          Image(this.getAvatarSrc(post))
            .width('18vp')
            .height('18vp')
            .borderRadius('9vp')
            .objectFit(ImageFit.Cover)
          Text(post.authorName)
            .fontSize('11fp')
            .fontColor('#999999')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)

        Row({ space: '2vp' }) {
          Image(this.likedPostIds.has(post.id) ? $r('app.media.like') : $r('app.media.unlike'))
            .width('14vp')
            .height('14vp')
          Text(post.likes.toString())
            .fontSize('11fp')
            .fontColor(this.likedPostIds.has(post.id) ? '#EB7142' : '#999999')
        }
        .hitTestBehavior(HitTestMode.Block)
        .onClick(() => {
          this.toggleLike(post);
        })
      }
      .width('100%')
      .padding({ left: '10vp', right: '10vp', top: '4vp', bottom: '10vp' })
    }
    .width('100%')
    .backgroundColor(Color.White)
    .borderRadius('10vp')
  }
}

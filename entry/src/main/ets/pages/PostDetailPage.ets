import { router, promptAction } from '@kit.ArkUI';
import { FoodPostClass, ReviewClass } from '../model/FoodPostModel';
import DataService from '../services/DataService';

@Entry
@Component
struct PostDetailPage {
  @State post: FoodPostClass | undefined = undefined;
  @State avgRating: number = 0;
  private postId: string = '';
  @State isBodyExpanded: boolean = false;
  @State needCollapse: boolean = false;
  @State isFollowing: boolean = false;
  @State isFollowedBy: boolean = false;
  @State isFollowBtnLoading: boolean = false;
  @State currentImageIndex: number = 0;
  @State reviewContent: string = '';
  @State isPostLiked: boolean = false;
  @State authorAvatarSrc: ResourceStr = $r('app.media.default_avatar');
  @State showReviewPanel: boolean = false;
  @State showRatingPanel: boolean = false;
  @State showReplyPanel: boolean = false;
  @State ratingValue: number = 0;
  @State selectedTab: number = 0;
  @State hasUserRated: boolean = false;
  @State replyContent: string = '';
  @State replyToReviewId: string = '';
  @State replyToUserName: string = '';
  @State reviewLikedIds: Set<string> = new Set();
  @State pendingReplyReviewId: string = '';
  @State pendingReplyUserName: string = '';

  isAuthor(): boolean {
    return DataService.isLoggedIn() && this.post !== undefined &&
      DataService.currentUser!.id === this.post.authorId;
  }

  getFollowBtnText(): string {
    if (this.isFollowing && this.isFollowedBy) return '互相关注';
    if (this.isFollowedBy) return '回关';
    if (this.isFollowing) return '已关注';
    return '关注';
  }

  followButtonActive(): boolean {
    return !this.isFollowing;
  }

  async toggleFollow(): Promise<void> {
    if (!this.post || !DataService.isLoggedIn()) {
      promptAction.showToast({ message: '请先登录', duration: 2000 });
      return;
    }
    if (this.isFollowing) {
      AlertDialog.show({
        title: '不再关注该作者？',
        message: '',
        primaryButton: { value: '取消', fontColor: '#8C8C8C', action: () => {} },
        secondaryButton: { value: '不再关注', fontColor: '#EB7142',
          action: () => { this.doUnfollow(); } }
      });
      return;
    }
    await this.doFollow();
  }

  async doFollow(): Promise<void> {
    if (!this.post) return;
    this.isFollowBtnLoading = true;
    try {
      await DataService.followUser(this.post.authorId);
      this.isFollowing = true;
      this.isFollowedBy = await DataService.isFollowedBy(this.post.authorId);
    } finally { this.isFollowBtnLoading = false; }
  }

  async doUnfollow(): Promise<void> {
    if (!this.post) return;
    this.isFollowBtnLoading = true;
    try {
      await DataService.unfollowUser(this.post.authorId);
      this.isFollowing = false;
    } finally { this.isFollowBtnLoading = false; }
  }

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, Object>;
    if (params && params['postId']) {
      this.postId = params['postId'] as string;
      this.loadPost();
    }
  }

  onPageShow(): void {
    if (this.postId) { this.loadPost(); }
  }

  async loadPost(): Promise<void> {
    this.post = await DataService.getPostById(this.postId);
    if (this.post) {
      this.authorAvatarSrc = this.post.authorAvatar ? this.post.authorAvatar : $r('app.media.default_avatar');
      this.isPostLiked = DataService.isPostLiked(this.post.id);
      this.reviewLikedIds = new Set(DataService.reviewLikedIds);
      this.avgRating = this.computeAvgRating(this.post);
      this.checkHasUserRated();
      if (!this.isAuthor() && DataService.isLoggedIn()) {
        this.isFollowing = await DataService.isFollowing(this.post!.authorId);
        this.isFollowedBy = await DataService.isFollowedBy(this.post!.authorId);
      }
    }
  }

  computeAvgRating(post: FoodPostClass): number {
    let total = 0; let count = 0;
    if (post.rating > 0) { total += post.rating; count += 1; }
    for (const r of post.reviews) {
      if (r.rating > 0) { total += r.rating; count += 1; }
    }
    return count > 0 ? total / count : 0;
  }

  async handleReviewLike(reviewId: string, userId: string, content: string): Promise<void> {
    if (!DataService.isLoggedIn()) {
      promptAction.showToast({ message: '请先登录', duration: 2000 }); return;
    }
    if (!this.post) return;
    const review = this.post.reviews.find((r: ReviewClass) => r.id === reviewId);
    // 乐观更新：立即切换点赞状态，实现零延迟反馈
    const wasLiked = this.reviewLikedIds.has(reviewId);
    if (wasLiked) {
      this.reviewLikedIds.delete(reviewId);
      if (review) { review.likes = Math.max(0, review.likes - 1); }
    } else {
      this.reviewLikedIds.add(reviewId);
      if (review) { review.likes = review.likes + 1; }
    }
    // 替换 Set 对象以触发 @State 刷新
    this.reviewLikedIds = new Set(this.reviewLikedIds);
    // 异步持久化（乐观更新已在上面完成，此处仅同步 DB）
    void DataService.toggleReviewLike(
      reviewId, this.post.id, userId, content, this.post.title);
  }

  async togglePostLike(): Promise<void> {
    if (!this.post) return;
    if (!DataService.isLoggedIn()) {
      promptAction.showToast({ message: '请先登录', duration: 2000 }); return;
    }
    const result = await DataService.toggleLikePost(this.post.id);
    this.isPostLiked = result.liked;
    this.post!.likes = result.likes;
  }

  formatTime(timestamp: number): string {
    const diff = Date.now() - timestamp;
    if (diff < 60000) return '刚刚';
    if (diff < 3600000) return Math.floor(diff / 60000) + '分钟前';
    if (diff < 86400000) return Math.floor(diff / 3600000) + '小时前';
    if (diff < 604800000) return Math.floor(diff / 86400000) + '天前';
    const d = new Date(timestamp);
    return d.getFullYear() + '-' + (d.getMonth() + 1) + '-' + d.getDate();
  }

  checkHasUserRated(): void {
    if (!this.post || !DataService.isLoggedIn()) { this.hasUserRated = false; return; }
    const userId = DataService.currentUser!.id;
    this.hasUserRated = this.post.reviews.some((r: ReviewClass) => r.userId === userId && r.rating > 0);
  }

  /** 获取当前用户已有的评分值（0 表示未评分） */
  getUserExistingRating(): number {
    if (!this.post || !DataService.isLoggedIn()) return 0;
    const userId = DataService.currentUser!.id;
    const existing = this.post.reviews.find((r: ReviewClass) => r.userId === userId && r.rating > 0);
    return existing ? existing.rating : 0;
  }

  /** 获取当前用户已有的评分 review id（用于更新） */
  getUserExistingRatingId(): string {
    if (!this.post || !DataService.isLoggedIn()) return '';
    const userId = DataService.currentUser!.id;
    const existing = this.post.reviews.find((r: ReviewClass) => r.userId === userId && r.rating > 0);
    return existing ? existing.id : '';
  }

  /** 提交评分：首次评分新增，已有评分则修改 */
  async submitRating(): Promise<void> {
    if (!DataService.isLoggedIn()) { promptAction.showToast({ message: '请先登录', duration: 2000 }); return; }
    if (this.isAuthor()) { promptAction.showToast({ message: '不能给自己的笔记评分哦', duration: 2000 }); return; }
    if (this.ratingValue === 0) { promptAction.showToast({ message: '请点亮星星评分', duration: 2000 }); return; }
    const wasRated = this.hasUserRated;
    if (wasRated) {
      const reviewId = this.getUserExistingRatingId();
      await DataService.updateReviewRating(reviewId, this.ratingValue);
    } else {
      await DataService.addReview(this.post!.id, this.ratingValue, '');
    }
    this.ratingValue = 0;
    this.showRatingPanel = false;
    await this.loadPost();
    const toastMsg = wasRated ? '评分已修改！' : '评分成功！';
    promptAction.showToast({ message: toastMsg, duration: 2000 });
    // 评分后若有待回复，自动弹出回复面板
    if (this.pendingReplyReviewId !== '') {
      this.replyToReviewId = this.pendingReplyReviewId;
      this.replyToUserName = this.pendingReplyUserName;
      this.replyContent = '';
      this.pendingReplyReviewId = '';
      this.pendingReplyUserName = '';
      this.showReplyPanel = true;
    }
  }

  async submitReview(): Promise<void> {
    if (!DataService.isLoggedIn()) { promptAction.showToast({ message: '请先登录', duration: 2000 }); return; }
    if (this.reviewContent.trim() === '') { promptAction.showToast({ message: '请输入评论内容', duration: 2000 }); return; }
    let rating = 0;
    if (this.post && DataService.isLoggedIn()) {
      const userId = DataService.currentUser!.id;
      const existing = this.post.reviews.find((r: ReviewClass) => r.userId === userId && r.rating > 0);
      if (existing) { rating = existing.rating; }
    }
    await DataService.addReview(this.post!.id, rating, this.reviewContent.trim());
    this.reviewContent = ''; this.showReviewPanel = false;
    await this.loadPost();
    promptAction.showToast({ message: '发布成功！', duration: 2000 });
  }

  async submitReply(): Promise<void> {
    if (!DataService.isLoggedIn()) { promptAction.showToast({ message: '请先登录', duration: 2000 }); return; }
    if (this.replyContent.trim() === '') { promptAction.showToast({ message: '请输入回复内容', duration: 2000 }); return; }
    await DataService.addReview(this.post!.id, 0, this.replyContent.trim(),
      this.replyToReviewId, this.replyToUserName);
    this.replyContent = ''; this.showReplyPanel = false;
    await this.loadPost();
    promptAction.showToast({ message: '回复成功！', duration: 2000 });
  }

  getRatingOnlyReviews(): ReviewClass[] {
    if (!this.post) return [];
    return this.post.reviews.filter((r: ReviewClass) => r.rating > 0 && r.content.trim() === '');
  }

  getTextReviews(): ReviewClass[] {
    if (!this.post) return [];
    return this.post.reviews.filter((r: ReviewClass) => r.content.trim() !== '');
  }

  /** 获取顶级评论（非回复） */
  getTopLevelReviews(): ReviewClass[] {
    if (!this.post) return [];
    return this.post.reviews.filter((r: ReviewClass) =>
      r.content.trim() !== '' && r.replyToReviewId === '');
  }

  /** 获取某条评论的所有子回复 */
  getRepliesForReview(reviewId: string): ReviewClass[] {
    if (!this.post) return [];
    return this.post.reviews.filter((r: ReviewClass) =>
      r.replyToReviewId === reviewId);
  }

  /** 点击评论触发回复：需先完成打分 */
  handleReplyClick(review: ReviewClass): void {
    if (!DataService.isLoggedIn()) {
      promptAction.showToast({ message: '请先登录', duration: 2000 });
      return;
    }
    if (this.isAuthor() || DataService.currentUser!.id === review.userId) {
      return;
    }
    // 检查是否已评分，未评分则先弹出评分面板
    if (!this.hasUserRated) {
      this.pendingReplyReviewId = review.id;
      this.pendingReplyUserName = review.userName;
      this.ratingValue = 0;
      this.showRatingPanel = true;
      return;
    }
    this.replyToReviewId = review.id;
    this.replyToUserName = review.userName;
    this.replyContent = '';
    this.showReplyPanel = true;
  }

  build() {
    Stack() {
      Column() {
        if (!this.post) {
          Column() {
            Text('帖子不存在').fontSize('16fp').fontColor('#999999')
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          this.AuthorRow()
          Scroll() {
            Column() {
              this.ImageCarousel()
              Text(this.post!.title).fontSize('19fp').fontWeight(700).fontColor('#1A1A1A').width('100%')
                .padding({ left: '16vp', right: '16vp' }).margin({ bottom: '8vp' })
              this.BodySection()
              this.LocationTag()
              this.RatingRow()
              Row({ space: '8vp' }) {
                Text(this.post!.category).fontSize('11fp').fontColor('#EB7142')
                  .backgroundColor('#FFF5F0').padding({ left: '8vp', right: '8vp', top: '2vp', bottom: '2vp' })
                  .borderRadius('4vp')
                ForEach(this.post!.tags, (tag: string) => {
                  Text('#' + tag).fontSize('11fp').fontColor('#8C8C8C')
                })
                Blank()
                Text(this.formatTime(this.post!.timestamp)).fontSize('11fp').fontColor('#BFBFBF')
              }.width('100%').padding({ left: '16vp', right: '16vp' }).margin({ bottom: '16vp' })
              Divider().strokeWidth('0.5vp').color('#F0F0F0').margin({ left: '16vp', right: '16vp', bottom: '16vp' })
              this.TabHeader()
              if (this.selectedTab === 0) { this.ReviewListContent() } else { this.RatingListContent() }
              Blank().height('60vp')
            }.alignItems(HorizontalAlign.Start).width('100%')
          }.layoutWeight(1).scrollBar(BarState.Off)
          this.BottomBar()
        }
      }.width('100%').height('100%').backgroundColor('#FFFFFF')
      if (this.showReviewPanel) { this.ReviewPanel() }
      if (this.showRatingPanel) { this.RatingPanel() }
      if (this.showReplyPanel) { this.ReplyPanel() }
    }.width('100%').height('100%')
  }

  @Builder TabHeader() {
    Row() {
      Row() {
        Text('用户评论').fontSize('17fp')
          .fontWeight(this.selectedTab === 0 ? 600 : 400)
          .fontColor(this.selectedTab === 0 ? '#1A1A1A' : '#BFBFBF')
        Text(' (' + this.getTextReviews().length + ')').fontSize('13fp').fontColor('#BFBFBF')
      }.onClick(() => { this.selectedTab = 0; })
      Row() {
        Text('用户评分').fontSize('17fp')
          .fontWeight(this.selectedTab === 1 ? 600 : 400)
          .fontColor(this.selectedTab === 1 ? '#1A1A1A' : '#BFBFBF')
        Text(' (' + this.getRatingOnlyReviews().length + ')').fontSize('13fp').fontColor('#BFBFBF')
      }.margin({ left: '24vp' }).onClick(() => { this.selectedTab = 1; })
    }.width('100%').padding({ left: '16vp', right: '16vp' }).margin({ bottom: '12vp' })
  }

  @Builder ReviewListContent() {
    if (this.getTopLevelReviews().length === 0) {
      Column() {
        Image($r('app.media.noMessage')).width('80vp').height('80vp').objectFit(ImageFit.Contain)
        Text('还没有评论哦').fontSize('13fp').fontColor('#BFBFBF').margin({ top: '8vp' })
      }.width('100%').padding({ top: '24vp', bottom: '24vp' })
        .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    } else {
      ForEach(this.getTopLevelReviews(), (review: ReviewClass) => {
        this.ReviewItem(review)
      }, (review: ReviewClass) => review.id)
    }
  }

  @Builder RatingListContent() {
    if (this.getRatingOnlyReviews().length === 0) {
      Column() {
        Image($r('app.media.noMessage')).width('80vp').height('80vp').objectFit(ImageFit.Contain)
        Text('还没有评分哦').fontSize('13fp').fontColor('#BFBFBF').margin({ top: '8vp' })
      }.width('100%').padding({ top: '24vp', bottom: '24vp' })
        .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    } else {
      ForEach(this.getRatingOnlyReviews(), (review: ReviewClass) => {
        this.RatingOnlyItem(review)
      }, (review: ReviewClass) => review.id)
    }
  }

  @Builder RatingPanel() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column().width('100%').height('100%').backgroundColor('#55000000')
        .onClick(() => { this.showRatingPanel = false; this.ratingValue = 0; this.pendingReplyReviewId = ''; this.pendingReplyUserName = ''; })
      Column() {
        Row() {
          Text('我要打分').fontSize('16fp').fontWeight(600).fontColor('#1A1A1A')
          Blank()
          Text('取消').fontSize('13fp').fontColor('#8C8C8C')
            .onClick(() => { this.showRatingPanel = false; this.ratingValue = 0; this.pendingReplyReviewId = ''; this.pendingReplyUserName = ''; })
        }.width('100%').padding({ left: '16vp', right: '16vp', top: '16vp', bottom: '12vp' })
        Divider().strokeWidth('0.5vp').color('#F0F0F0')
        Column() {
          Row({ space: '12vp' }) {
            Text('评分').fontSize('14fp').fontColor('#595959')
            Row({ space: '8vp' }) {
              ForEach([1, 2, 3, 4, 5], (star: number) => {
                Text(star <= this.ratingValue ? '★' : '☆').fontSize('36fp')
                  .fontColor(star <= this.ratingValue ? '#EB7142' : '#D9D9D9')
                  .onClick(() => { this.ratingValue = star; })
              })
            }
          }.alignItems(VerticalAlign.Center).margin({ bottom: '24vp' })
          Button(this.hasUserRated ? '修改评分' : '提交评分').width('100%').height('44vp').fontSize('15fp')
            .fontColor(Color.White)
            .backgroundColor(this.ratingValue > 0 ? '#EB7142' : '#D9D9D9')
            .borderRadius('10vp').onClick(() => { this.submitRating(); })
        }.width('100%').padding({ left: '16vp', right: '16vp', top: '24vp', bottom: '24vp' })
      }.width('100%').backgroundColor(Color.White).borderRadius({ topLeft: '16vp', topRight: '16vp' })
    }.width('100%').height('100%')
  }

  @Builder ReviewPanel() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column().width('100%').height('100%').backgroundColor('#55000000')
        .onClick(() => { this.showReviewPanel = false; this.reviewContent = ''; })
      Column() {
        Row() {
          Text('写评论').fontSize('16fp').fontWeight(600).fontColor('#1A1A1A')
          Blank()
          Text('取消').fontSize('13fp').fontColor('#8C8C8C')
            .onClick(() => { this.showReviewPanel = false; this.reviewContent = ''; })
        }.width('100%').padding({ left: '16vp', right: '16vp', top: '16vp', bottom: '12vp' })
        Divider().strokeWidth('0.5vp').color('#F0F0F0')
        Column() {
          if (this.hasUserRated) {
            Text('你的评分已提交，写下你的探店感受吧').fontSize('12fp').fontColor('#8C8C8C').margin({ bottom: '12vp' })
          }
          TextArea({ placeholder: '写下你的探店感受吧…' }).height('120vp').width('100%')
            .fontSize('14fp').placeholderColor('#BFBFBF').backgroundColor('#F8F8F8')
            .borderRadius('10vp').padding({ left: '14vp', top: '12vp', right: '14vp', bottom: '12vp' })
            .onChange((value: string) => { this.reviewContent = value; })
          Button('发送').width('100%').height('44vp').fontSize('15fp').fontColor(Color.White)
            .backgroundColor(this.reviewContent.trim() !== '' ? '#EB7142' : '#D9D9D9')
            .borderRadius('10vp').margin({ top: '16vp' }).onClick(() => { this.submitReview(); })
        }.width('100%').padding({ left: '16vp', right: '16vp', top: '16vp', bottom: '24vp' })
      }.width('100%').backgroundColor(Color.White).borderRadius({ topLeft: '16vp', topRight: '16vp' })
    }.width('100%').height('100%')
  }

  @Builder ReplyPanel() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column().width('100%').height('100%').backgroundColor('#55000000')
        .onClick(() => { this.showReplyPanel = false; this.replyContent = ''; })
      Column() {
        Row() {
          Text('回复 @' + this.replyToUserName).fontSize('16fp').fontWeight(600).fontColor('#1A1A1A')
          Blank()
          Text('取消').fontSize('13fp').fontColor('#8C8C8C')
            .onClick(() => { this.showReplyPanel = false; this.replyContent = ''; })
        }.width('100%').padding({ left: '16vp', right: '16vp', top: '16vp', bottom: '12vp' })
        Divider().strokeWidth('0.5vp').color('#F0F0F0')
        Column() {
          TextArea({ placeholder: '写下你的回复…' }).height('100vp').width('100%')
            .fontSize('14fp').placeholderColor('#BFBFBF').backgroundColor('#F8F8F8')
            .borderRadius('10vp').padding({ left: '14vp', top: '12vp', right: '14vp', bottom: '12vp' })
            .onChange((value: string) => { this.replyContent = value; })
          Button('发送回复').width('100%').height('44vp').fontSize('15fp').fontColor(Color.White)
            .backgroundColor(this.replyContent.trim() !== '' ? '#EB7142' : '#D9D9D9')
            .borderRadius('10vp').margin({ top: '16vp' }).onClick(() => { this.submitReply(); })
        }.width('100%').padding({ left: '16vp', right: '16vp', top: '16vp', bottom: '24vp' })
      }.width('100%').backgroundColor(Color.White).borderRadius({ topLeft: '16vp', topRight: '16vp' })
    }.width('100%').height('100%')
  }

  @Builder ImageCarousel() {
    Column() {
      if (this.post!.imageSrcs.length <= 1) {
        Image(this.post!.imageSrc).width('100%').height('280vp').objectFit(ImageFit.Cover)
      } else {
        Stack({ alignContent: Alignment.Bottom }) {
          Swiper() {
            ForEach(this.post!.imageSrcs, (src: string) => {
              Image(src).width('100%').height('280vp').objectFit(ImageFit.Cover)
            }, (_src: string, index: number) => index.toString())
          }.autoPlay(false).loop(true).indicator(false)
            .onChange((index: number) => { this.currentImageIndex = index; })
            .width('100%').height('280vp')
          Row({ space: '6vp' }) {
            ForEach(this.post!.imageSrcs, (_src: string, index: number) => {
              Stack().width(this.currentImageIndex === index ? '7vp' : '5vp')
                .height(this.currentImageIndex === index ? '7vp' : '5vp')
                .borderRadius('50%')
                .backgroundColor(this.currentImageIndex === index ? '#EB7142' : 'rgba(255,255,255,0.7)')
            })
          }.padding({ bottom: '12vp' }).width('100%').justifyContent(FlexAlign.Center).position({ bottom: 0 })
        }.width('100%').height('280vp')
      }
    }.width('100%').margin({ bottom: '12vp' })
  }

  @Builder AuthorRow() {
    Row() {
      Image($r('app.media.left')).width('24vp').height('24vp')
        .onClick(() => router.back()).margin({ right: '10vp' })
      Row({ space: '8vp' }) {
        Image(this.authorAvatarSrc).width('36vp').height('36vp').borderRadius('18vp').objectFit(ImageFit.Cover)
        Text(this.post!.authorName).fontSize('15fp').fontWeight(FontWeight.Medium).fontColor('#1A1A1A')
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }.layoutWeight(1).constraintSize({ minWidth: 0 }).onClick(() => {
        if (this.isAuthor()) { AppStorage.setOrCreate('switchToTab', 4); router.back(); }
        else {
          AppStorage.setOrCreate('targetUserId', this.post!.authorId);
          router.pushUrl({ url: 'pages/UserProfilePage', params: { userId: this.post!.authorId } });
        }
      })
      if (!this.isAuthor()) {
        Button(this.getFollowBtnText()).height('28vp')
          .constraintSize({ minWidth: this.isFollowing && this.isFollowedBy ? undefined : '68vp' })
          .fontSize('12fp').fontWeight(FontWeight.Normal)
          .fontColor(this.followButtonActive() ? '#EB7142' : '#8C8C8C').backgroundColor('#FFFFFF')
          .border({ width: '1vp', color: this.followButtonActive() ? '#EB7142' : '#D9D9D9', radius: '14vp' })
          .padding({ left: '14vp', right: '14vp' }).enabled(!this.isFollowBtnLoading)
          .onClick(() => this.toggleFollow())
      }
    }.width('100%').height('50vp').alignItems(VerticalAlign.Center)
      .padding({ left: '16vp', right: '16vp' }).backgroundColor('#FFFFFF')
      .border({ width: { bottom: '0.5vp' }, color: '#F5F5F5' })
  }

  @Builder BodySection() {
    Column() {
      Text(this.post!.description).fontSize('14fp').fontColor('#333333').lineHeight('22vp')
        .width('100%').maxLines(this.isBodyExpanded ? undefined : 3)
        .textOverflow({ overflow: TextOverflow.Ellipsis }).id('body-text')
      if (this.needCollapse || this.isBodyExpanded) {
        Text(this.isBodyExpanded ? '收起' : '展开全文').fontSize('13fp').fontColor('#EB7142')
          .margin({ top: '4vp' }).onClick(() => { this.isBodyExpanded = !this.isBodyExpanded; })
      }
    }.width('100%').padding({ left: '16vp', right: '16vp' }).margin({ bottom: '10vp' })
      .onAreaChange((_oldValue: Area, newValue: Area) => {
        if ((newValue.height as number) > 70) { this.needCollapse = true; }
      })
  }

  @Builder LocationTag() {
    Row({ space: '4vp' }) {
      Image($r('app.media.location_black')).width('14vp').height('14vp')
      Text(this.post!.locationAddress
        ? this.post!.location + ' · ' + this.post!.locationAddress
        : this.post!.location)
        .fontSize('12fp').fontColor('#8C8C8C').maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis }).constraintSize({ maxWidth: '135vp' })
        .gesture(LongPressGesture().onAction(() => {
          const addr = this.post!.locationAddress
            ? this.post!.location + ' · ' + this.post!.locationAddress
            : this.post!.location;
          promptAction.showToast({ message: addr, duration: 3000 });
        }))
    }.padding({ left: '8vp', right: '8vp', top: '5vp', bottom: '5vp' })
      .backgroundColor('#F5F5F5').borderRadius('6vp').margin({ left: '16vp', bottom: '10vp' })
  }

  @Builder RatingRow() {
    Row() {
      Row({ space: '6vp' }) {
        Text('评分').fontSize('13fp').fontColor('#595959')
        Row({ space: '2vp' }) {
          ForEach([1, 2, 3, 4, 5], (star: number) => {
            Text(star <= Math.round(this.avgRating) ? '★' : '☆')
              .fontSize('14fp').fontColor(star <= Math.round(this.avgRating) ? '#EB7142' : '#D9D9D9')
          })
        }
        Text(this.avgRating.toFixed(1)).fontSize('15fp').fontWeight(FontWeight.Bold).fontColor('#EB7142')
      }
      Blank()
      if (this.post!.price) {
        Text('¥' + this.post!.price.replace(/[¥￥\/人]/g, '') + '/人')
          .fontSize('13fp').fontColor('#EB7142').fontWeight(FontWeight.Medium)
      }
    }.width('100%').justifyContent(FlexAlign.SpaceBetween)
      .padding({ left: '16vp', right: '16vp' }).margin({ bottom: '10vp' })
  }

  @Builder ReviewItem(review: ReviewClass) {
    Column() {
      Row() {
        Column() {
          if (review.avatar !== '') {
            Image(review.avatar).width('32vp').height('32vp').borderRadius('16vp').objectFit(ImageFit.Cover)
          } else {
            Text(review.userName.charAt(0).toUpperCase()).fontSize('12fp').fontColor(Color.White)
              .fontWeight(FontWeight.Bold).width('32vp').height('32vp').lineHeight('32vp')
              .borderRadius('16vp').backgroundColor('#EB7142').textAlign(TextAlign.Center)
          }
        }.onClick(() => {
          if (DataService.isLoggedIn() && DataService.currentUser!.id === review.userId) {
            AppStorage.setOrCreate('switchToTab', 4); router.back();
          } else {
            AppStorage.setOrCreate('targetUserId', review.userId);
            router.pushUrl({ url: 'pages/UserProfilePage', params: { userId: review.userId } });
          }
        })
        Column() {
          Row({ space: '6vp' }) {
            Text(review.userId === this.post!.authorId ? review.userName + ' · 作者' : review.userName).fontSize('13fp').fontWeight(FontWeight.Medium).fontColor('#1A1A1A')
            Row({ space: '1vp' }) {
              ForEach([1, 2, 3, 4, 5], (star: number) => {
                Text(star <= review.rating ? '★' : '☆').fontSize('11fp')
                  .fontColor(star <= review.rating ? '#EB7142' : '#D9D9D9')
              })
            }
          }
          Text(this.formatTime(review.timestamp)).fontSize('10fp').fontColor('#BFBFBF').margin({ top: '2vp' })
        }.alignItems(HorizontalAlign.Start).margin({ left: '10vp' })
        Blank()
        if (DataService.isLoggedIn() && DataService.currentUser!.id === review.userId) {
          Text('删除').fontSize('11fp').fontColor('#FF4D4F')
            .padding({ left: '6vp', right: '6vp', top: '2vp', bottom: '2vp' })
            .onClick(() => {
              AlertDialog.show({
                title: '确认删除该评论？',
                message: '删除后将不可恢复',
                primaryButton: { value: '取消', fontColor: '#8C8C8C', action: () => {} },
                secondaryButton: { value: '确认删除', fontColor: '#FF4D4F',
                  action: async () => {
                    const ok = await DataService.deleteReview(this.post!.id, review.id);
                    if (ok) { await this.loadPost(); promptAction.showToast({ message: '评价已删除', duration: 1500 }); }
                  }
                }
              });
            })
        }
      }.width('100%')
      if (review.content.trim() !== '') {
        Text(review.content).fontSize('14fp').fontColor('#333333').lineHeight('20vp')
          .width('100%').margin({ top: '8vp', left: '42vp' })
          .onClick(() => { this.handleReplyClick(review); })
      }
      Row({ space: '3vp' }) {
        Image(this.reviewLikedIds.has(review.id) ? $r('app.media.like') : $r('app.media.unlike'))
          .width('14vp').height('14vp')
        Text(review.likes.toString()).fontSize('11fp')
          .fontColor(this.reviewLikedIds.has(review.id) ? '#EB7142' : '#BFBFBF')
      }.margin({ top: '8vp' }).alignSelf(ItemAlign.End)
        .onClick(() => { this.handleReviewLike(review.id, review.userId, review.content); })
      // ── 子回复嵌套渲染 ──
      if (this.getRepliesForReview(review.id).length > 0) {
        Column() {
          ForEach(this.getRepliesForReview(review.id), (reply: ReviewClass) => {
            this.ReplySubItem(reply)
          }, (reply: ReviewClass) => reply.id)
        }.margin({ top: '10vp' })
      }
    }.width('100%').padding({ left: '16vp', right: '16vp', top: '12vp', bottom: '12vp' })
      .border({ width: { bottom: '0.5vp' }, color: '#F5F5F5' })
  }

  /** 子回复条目：缩进一个头像距离（42vp），不显示头像、不显示回复按钮 */
  @Builder ReplySubItem(reply: ReviewClass) {
    Column() {
      Row() {
        Column() {
          Row({ space: '6vp' }) {
            Text(reply.userId === this.post!.authorId ? reply.userName + ' · 作者' : reply.userName)
              .fontSize('12fp').fontWeight(FontWeight.Medium).fontColor('#1A1A1A')
            Text('回复').fontSize('11fp').fontColor('#BFBFBF')
          }
          Text(this.formatTime(reply.timestamp)).fontSize('10fp').fontColor('#BFBFBF').margin({ top: '2vp' })
        }.alignItems(HorizontalAlign.Start)
        Blank()
        if (DataService.isLoggedIn() && DataService.currentUser!.id === reply.userId) {
          Text('删除').fontSize('10fp').fontColor('#FF4D4F')
            .padding({ left: '4vp', right: '4vp', top: '2vp', bottom: '2vp' })
            .onClick(() => {
              AlertDialog.show({
                title: '确认删除该回复？',
                message: '删除后将不可恢复',
                primaryButton: { value: '取消', fontColor: '#8C8C8C', action: () => {} },
                secondaryButton: { value: '确认删除', fontColor: '#FF4D4F',
                  action: async () => {
                    const ok = await DataService.deleteReview(this.post!.id, reply.id);
                    if (ok) { await this.loadPost(); promptAction.showToast({ message: '回复已删除', duration: 1500 }); }
                  }
                }
              });
            })
        }
      }.width('100%')
      if (reply.content.trim() !== '') {
        Text(reply.content).fontSize('13fp').fontColor('#333333').lineHeight('18vp')
          .width('100%').margin({ top: '6vp' })
          .onClick(() => { this.handleReplyClick(reply); })
      }
      Row({ space: '3vp' }) {
        Image(this.reviewLikedIds.has(reply.id) ? $r('app.media.like') : $r('app.media.unlike'))
          .width('12vp').height('12vp')
        Text(reply.likes.toString()).fontSize('10fp')
          .fontColor(this.reviewLikedIds.has(reply.id) ? '#EB7142' : '#BFBFBF')
      }.margin({ top: '6vp' }).alignSelf(ItemAlign.End)
        .onClick(() => { this.handleReviewLike(reply.id, reply.userId, reply.content); })
    }.width('100%').padding({ top: '6vp', bottom: '6vp' })
      .margin({ left: '42vp' })
      .border({ width: { bottom: '0.5vp' }, color: '#F0F0F0' })
  }

  @Builder RatingOnlyItem(review: ReviewClass) {
    Column() {
      Row() {
        Column() {
          if (review.avatar !== '') {
            Image(review.avatar).width('32vp').height('32vp').borderRadius('16vp').objectFit(ImageFit.Cover)
          } else {
            Text(review.userName.charAt(0).toUpperCase()).fontSize('12fp').fontColor(Color.White)
              .fontWeight(FontWeight.Bold).width('32vp').height('32vp').lineHeight('32vp')
              .borderRadius('16vp').backgroundColor('#EB7142').textAlign(TextAlign.Center)
          }
        }.onClick(() => {
          if (DataService.isLoggedIn() && DataService.currentUser!.id === review.userId) {
            AppStorage.setOrCreate('switchToTab', 4); router.back();
          } else {
            AppStorage.setOrCreate('targetUserId', review.userId);
            router.pushUrl({ url: 'pages/UserProfilePage', params: { userId: review.userId } });
          }
        })
        Column() {
          Text(review.userId === this.post!.authorId ? review.userName + ' · 作者' : review.userName).fontSize('13fp').fontWeight(FontWeight.Medium).fontColor('#1A1A1A')
          Text(this.formatTime(review.timestamp)).fontSize('10fp').fontColor('#BFBFBF').margin({ top: '2vp' })
        }.alignItems(HorizontalAlign.Start).margin({ left: '10vp' })
        Blank()
        Row({ space: '2vp' }) {
          ForEach([1, 2, 3, 4, 5], (star: number) => {
            Text(star <= review.rating ? '★' : '☆').fontSize('14fp')
              .fontColor(star <= review.rating ? '#EB7142' : '#D9D9D9')
          })
        }
        if (DataService.isLoggedIn() && DataService.currentUser!.id === review.userId) {
          Text('删除').fontSize('11fp').fontColor('#FF4D4F').margin({ left: '8vp' })
            .padding({ left: '6vp', right: '6vp', top: '2vp', bottom: '2vp' })
            .onClick(() => {
              AlertDialog.show({
                title: '确认删除该评分？',
                message: '删除后将不可恢复',
                primaryButton: { value: '取消', fontColor: '#8C8C8C', action: () => {} },
                secondaryButton: { value: '确认删除', fontColor: '#FF4D4F',
                  action: async () => {
                    const ok = await DataService.deleteReview(this.post!.id, review.id);
                    if (ok) { await this.loadPost(); promptAction.showToast({ message: '评分已删除', duration: 1500 }); }
                  }
                }
              });
            })
        }
      }.width('100%')
    }.width('100%').padding({ left: '16vp', right: '16vp', top: '10vp', bottom: '10vp' })
      .border({ width: { bottom: '0.5vp' }, color: '#F5F5F5' })
  }

  @Builder BottomBar() {
    Row() {
      Row({ space: '6vp' }) {
        Image($r('app.media.pencil')).width('16vp').height('16vp').fillColor('#BFBFBF')
        Text('写评论').fontSize('13fp').fontColor('#BFBFBF')
      }.layoutWeight(1).height('36vp').padding({ left: '12vp' })
        .backgroundColor('#F5F5F5').borderRadius('18vp').alignItems(VerticalAlign.Center)
        .onClick(() => {
          if (!DataService.isLoggedIn()) { promptAction.showToast({ message: '请先登录', duration: 2000 }); return; }
          if (!this.isAuthor() && !this.hasUserRated) { promptAction.showToast({ message: '请先评分后再评论', duration: 2000 }); return; }

          this.showReviewPanel = true;
        })
      Row({ space: '4vp' }) {
        Image($r('app.media.pingfen')).width('18vp').height('18vp')
        Text('我要打分').fontSize('12fp').fontColor(this.isAuthor() ? '#BFBFBF' : '#595959')
      }.padding({ left: '10vp', right: '10vp', top: '8vp', bottom: '8vp' })
        .onClick(() => {
          if (!DataService.isLoggedIn()) { promptAction.showToast({ message: '请先登录', duration: 2000 }); return; }
          if (this.isAuthor()) { return; }
          this.ratingValue = this.getUserExistingRating();
          this.showRatingPanel = true;
        })
      Divider().vertical(true).height('16vp').strokeWidth('0.8vp').color('#E8E8E8')
        .margin({ left: '2vp', right: '2vp' })
      Row({ space: '4vp' }) {
        Image($r('app.media.go')).width('18vp').height('18vp')
        Text('我要去').fontSize('12fp').fontColor('#595959')
      }.padding({ left: '8vp', right: '8vp', top: '8vp', bottom: '8vp' })
        .onClick(() => {
          router.pushUrl({ url: 'pages/MapPage',
            params: { 'centerLat': this.post!.latitude, 'centerLng': this.post!.longitude,
              'centerName': this.post!.location } });
        })
      Divider().vertical(true).height('16vp').strokeWidth('0.8vp').color('#E8E8E8')
        .margin({ left: '2vp', right: '2vp' })
      Row({ space: '3vp' }) {
        Image(this.isPostLiked ? $r('app.media.like') : $r('app.media.unlike')).width('20vp').height('20vp')
        Text(this.post!.likes.toString()).fontSize('12fp')
          .fontColor(this.isPostLiked ? '#EB7142' : '#595959')
      }.padding({ left: '4vp', right: '4vp', top: '8vp', bottom: '8vp' })
        .onClick(() => { this.togglePostLike(); })
    }.width('100%').height('52vp').padding({ left: '12vp', right: '12vp' })
      .backgroundColor('#FFFFFF').border({ width: { top: '0.5vp' }, color: '#F0F0F0' })
  }
}

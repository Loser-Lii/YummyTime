import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { FoodPostClass, ReviewClass } from '../model/FoodPostModel';
import DataService from '../services/DataService';

/**
 * 底部滑出的笔记详情面板 —— 布局完全复用 PostDetailPage 的 @Builder
 * 差异：去掉 AuthorRow / BottomBar，底部固定「进入笔记」按钮
 */
@Component
export struct NoteDetailSheet {
  @Prop postId: string = '';
  onClose?: () => void;
  onNavigate?: () => void;

  @State post: FoodPostClass | undefined = undefined;
  @State avgRating: number = 0;

  // ── 正文折叠 ──
  @State isBodyExpanded: boolean = false;
  @State needCollapse: boolean = false;

  // ── 图片轮播 ──
  @State currentImageIndex: number = 0;

  // ── 评价点赞 ──
  @State likedReviewIds: Set<string> = new Set();
  @State reviewLikesMap: Map<string, number> = new Map();

  aboutToAppear(): void {
    this.loadPost();
  }

  async loadPost(): Promise<void> {
    this.post = await DataService.getPostById(this.postId);
    if (this.post) {
      this.avgRating = DataService.getAverageRating(this.post);
      this.initReviewLikes();
    }
  }

  initReviewLikes(): void {
    const map = new Map<string, number>();
    if (this.post) {
      for (const r of this.post.reviews) {
        map.set(r.id, r.likes);
      }
    }
    this.reviewLikesMap = map;
  }

  getReviewLikes(reviewId: string): number {
    return this.reviewLikesMap.get(reviewId) ?? 0;
  }

  toggleReviewLike(reviewId: string): void {
    const newLiked = new Set(this.likedReviewIds);
    const likesMap = new Map(this.reviewLikesMap);
    if (newLiked.has(reviewId)) {
      newLiked.delete(reviewId);
      likesMap.set(reviewId, Math.max(0, (likesMap.get(reviewId) ?? 0) - 1));
    } else {
      newLiked.add(reviewId);
      likesMap.set(reviewId, (likesMap.get(reviewId) ?? 0) + 1);
    }
    this.likedReviewIds = newLiked;
    this.reviewLikesMap = likesMap;
  }

  // ── 导航到探店位置 ──
  navigateToStore(): void {
    if (!this.post || (!this.post.latitude && !this.post.longitude)) {
      promptAction.showToast({ message: '暂无位置信息', duration: 2000 });
      return;
    }
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const wantParam: Record<string, Object> = {
      'sceneType': 2, // 导航场景
      'destinationLatitude': this.post.latitude,
      'destinationLongitude': this.post.longitude,
      'destinationName': this.post.location || this.post.title
    };
    const callback: common.AbilityStartCallback = {
      onError: (code: number, name: string, message: string) => {
        promptAction.showToast({ message: '无法打开导航', duration: 2000 });
      }
    };
    context.startAbilityByType('navigation', wantParam, callback, (err) => {
      if (err) {
        promptAction.showToast({ message: '无法打开导航', duration: 2000 });
      }
    });
  }

  formatTime(timestamp: number): string {
    const diff = Date.now() - timestamp;
    if (diff < 60 * 1000) return '刚刚';
    if (diff < 60 * 60 * 1000) return Math.floor(diff / (60 * 1000)) + '分钟前';
    if (diff < 24 * 60 * 60 * 1000) return Math.floor(diff / (60 * 60 * 1000)) + '小时前';
    if (diff < 7 * 24 * 60 * 60 * 1000) return Math.floor(diff / (24 * 60 * 60 * 1000)) + '天前';
    const date = new Date(timestamp);
    return `${date.getFullYear()}-${date.getMonth() + 1}-${date.getDate()}`;
  }

  build() {
    Column() {
      if (!this.post) {
        Column() {
          LoadingProgress()
            .width('24vp')
            .height('24vp')
            .color('#EB7142')
          Text('加载中...')
            .fontSize('13fp')
            .fontColor('#999')
            .margin({ top: '8vp' })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        // ═══════ 顶部关闭栏 ═══════
        Stack({ alignContent: Alignment.Center }) {
          Text('探店详情')
            .fontSize('14fp')
            .fontWeight(FontWeight.Medium)
            .fontColor('#1A1A1A')
            .width('100%')
            .textAlign(TextAlign.Center)
          Row() {
            Image($r('app.media.left'))
              .width('24vp')
              .height('24vp')
              .rotate({ angle: 270 })
              .onClick(() => {
                if (this.onClose) {
                  this.onClose();
                }
              })
            Blank()
          }
          .width('100%')
        }
        .width('100%')
        .height('48vp')
        .padding({ left: '16vp', right: '16vp' })
        .backgroundColor(Color.White)
        .border({ width: { bottom: '0.5vp' }, color: '#F5F5F5' })

        // ═══════ 纵向滚动内容（复用 PostDetailPage builder） ═══════
        Scroll() {
          Column() {
            // ── 图片轮播 ──
            this.ImageCarousel()

            // ── 笔记标题 ──
            Text(this.post!.title)
              .fontSize('19fp')
              .fontWeight(700)
              .fontColor('#1A1A1A')
              .width('100%')
              .padding({ left: '16vp', right: '16vp' })
              .margin({ bottom: '8vp' })

            // ── 笔记正文（可折叠） ──
            this.BodySection()

            // ── 位置标签 ──
            this.LocationTag()

            // ── 评分行 ──
            this.RatingRow()

            // ── 分类标签 + 发布时间 ──
            Row({ space: '8vp' }) {
              Text(this.post!.category)
                .fontSize('11fp')
                .fontColor('#EB7142')
                .backgroundColor('#FFF5F0')
                .padding({ left: '8vp', right: '8vp', top: '2vp', bottom: '2vp' })
                .borderRadius('4vp')
              ForEach(this.post!.tags, (tag: string) => {
                Text('#' + tag)
                  .fontSize('11fp')
                  .fontColor('#8C8C8C')
              })
              Blank()
              Text(this.formatTime(this.post!.timestamp))
                .fontSize('11fp')
                .fontColor('#BFBFBF')
            }
            .width('100%')
            .padding({ left: '16vp', right: '16vp' })
            .margin({ bottom: '16vp' })

            Divider()
              .strokeWidth('0.5vp')
              .color('#F0F0F0')
              .margin({ left: '16vp', right: '16vp', bottom: '16vp' })

            // ═══════ 用户评价区 ═══════
            this.ReviewHeader()

            // ── 评价列表 ──
            if (this.post!.reviews.length === 0) {
              Column() {
                Image($r('app.media.noMessage'))
                  .width('80vp')
                  .height('80vp')
                  .objectFit(ImageFit.Contain)
                Text('还没有评价哦')
                  .fontSize('13fp')
                  .fontColor('#BFBFBF')
                  .margin({ top: '8vp' })
              }
              .width('100%')
              .padding({ top: '24vp', bottom: '24vp' })
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
            } else {
              ForEach(this.post!.reviews, (review: ReviewClass) => {
                this.ReviewItem(review)
              }, (review: ReviewClass) => review.id)
            }

            // 底部留白（给固定按钮让位）
            Blank().height('60vp')
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .backgroundColor(Color.White)

        // ═══════ 底部固定按钮区：导航 + 进入笔记 ═══════
        Row({ space: '12vp' }) {
          Button('导航')
            .layoutWeight(1)
            .height('44vp')
            .fontSize('15fp')
            .fontColor('#EB7142')
            .backgroundColor(Color.White)
            .border({ width: '1vp', color: '#EB7142', radius: '22vp' })
            .onClick(() => {
              if (this.onNavigate) {
                this.onNavigate();
              } else {
                this.navigateToStore();
              }
            })
          Button('进入笔记')
            .layoutWeight(1)
            .height('44vp')
            .fontSize('15fp')
            .fontColor(Color.White)
            .backgroundColor('#EB7142')
            .borderRadius('22vp')
            .onClick(() => {
              router.pushUrl({
                url: 'pages/PostDetailPage',
                params: { 'postId': this.postId }
              });
              if (this.onClose) {
                this.onClose();
              }
            })
        }
        .width('100%')
        .height('60vp')
        .padding({ left: '16vp', right: '16vp' })
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#FFFFFF')
        .border({ width: { top: '0.5vp' }, color: '#F0F0F0' })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.White)
  }

  // ═══════ 以下 @Builder 全部复用自 PostDetailPage ═══════

  // ── 图片轮播 ──
  @Builder
  ImageCarousel() {
    Column() {
      if (this.post!.imageSrcs.length <= 1) {
        Image(this.post!.imageSrc)
          .width('100%')
          .height('280vp')
          .objectFit(ImageFit.Cover)
      } else {
        Stack({ alignContent: Alignment.Bottom }) {
          Swiper() {
            ForEach(this.post!.imageSrcs, (src: string) => {
              Image(src)
                .width('100%')
                .height('280vp')
                .objectFit(ImageFit.Cover)
            }, (_src: string, index: number) => index.toString())
          }
          .autoPlay(false)
          .loop(true)
          .indicator(false)
          .onChange((index: number) => {
            this.currentImageIndex = index;
          })
          .width('100%')
          .height('280vp')

          Row({ space: '6vp' }) {
            ForEach(this.post!.imageSrcs, (_src: string, index: number) => {
              Stack()
                .width(this.currentImageIndex === index ? '7vp' : '5vp')
                .height(this.currentImageIndex === index ? '7vp' : '5vp')
                .borderRadius('50%')
                .backgroundColor(this.currentImageIndex === index ? '#EB7142' : 'rgba(255,255,255,0.7)')
            })
          }
          .padding({ bottom: '12vp' })
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .position({ bottom: 0 })
        }
        .width('100%')
        .height('280vp')
      }
    }
    .width('100%')
    .margin({ bottom: '12vp' })
  }

  // ── 正文（可折叠） ──
  @Builder
  BodySection() {
    Column() {
      Text(this.post!.description)
        .fontSize('14fp')
        .fontColor('#333333')
        .lineHeight('22vp')
        .width('100%')
        .maxLines(this.isBodyExpanded ? undefined : 3)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .id('body-text')

      if (this.needCollapse || this.isBodyExpanded) {
        Text(this.isBodyExpanded ? '收起' : '展开全文')
          .fontSize('13fp')
          .fontColor('#EB7142')
          .margin({ top: '4vp' })
          .onClick(() => {
            this.isBodyExpanded = !this.isBodyExpanded;
          })
      }
    }
    .width('100%')
    .padding({ left: '16vp', right: '16vp' })
    .margin({ bottom: '10vp' })
    .onAreaChange((_oldValue: Area, newValue: Area) => {
      if ((newValue.height as number) > 70) {
        this.needCollapse = true;
      }
    })
  }

  // ── 位置标签（长按查看完整地址） ──
  @Builder
  LocationTag() {
    Row({ space: '4vp' }) {
      Image($r('app.media.location_black'))
        .width('14vp')
        .height('14vp')
      Text(this.post!.locationAddress
        ? this.post!.location + ' · ' + this.post!.locationAddress
        : this.post!.location)
        .fontSize('12fp')
        .fontColor('#8C8C8C')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: '135vp' })
        .gesture(
          LongPressGesture()
            .onAction(() => {
              const addr = this.post!.locationAddress
                ? this.post!.location + ' · ' + this.post!.locationAddress
                : this.post!.location;
              promptAction.showToast({ message: addr, duration: 3000 });
            })
        )
    }
    .padding({ left: '8vp', right: '8vp', top: '5vp', bottom: '5vp' })
    .backgroundColor('#F5F5F5')
    .borderRadius('6vp')
    .margin({ left: '16vp', bottom: '10vp' })
  }

  // ── 评分行 + 人均 ──
  @Builder
  RatingRow() {
    Row() {
      Row({ space: '6vp' }) {
        Text('评分')
          .fontSize('13fp')
          .fontColor('#595959')
        Row({ space: '2vp' }) {
          ForEach([1, 2, 3, 4, 5], (star: number) => {
            Text(star <= Math.round(this.avgRating) ? '★' : '☆')
              .fontSize('14fp')
              .fontColor(star <= Math.round(this.avgRating) ? '#EB7142' : '#D9D9D9')
          })
        }
        Text(this.avgRating.toFixed(1))
          .fontSize('15fp')
          .fontWeight(FontWeight.Bold)
          .fontColor('#EB7142')
      }

      Blank()

      if (this.post!.price) {
        Text('¥' + this.post!.price.replace(/[¥￥\/人]/g, '') + '/人')
          .fontSize('13fp')
          .fontColor('#EB7142')
          .fontWeight(FontWeight.Medium)
      }
    }
    .width('100%')
    .justifyContent(FlexAlign.SpaceBetween)
    .padding({ left: '16vp', right: '16vp' })
    .margin({ bottom: '10vp' })
  }

  // ── 评价区标题（右侧不显示评分） ──
  @Builder
  ReviewHeader() {
    Row() {
      Text('用户评价')
        .fontSize('17fp')
        .fontWeight(600)
        .fontColor('#1A1A1A')
      Text(` (${this.post!.reviews.length})`)
        .fontSize('13fp')
        .fontColor('#BFBFBF')
    }
    .width('100%')
    .padding({ left: '16vp', right: '16vp' })
    .margin({ bottom: '12vp' })
  }

  // ── 单条评价 ──
  @Builder
  ReviewItem(review: ReviewClass) {
    Column() {
      Row() {
        if (review.avatar !== '') {
          Image(review.avatar)
            .width('32vp')
            .height('32vp')
            .borderRadius('16vp')
            .objectFit(ImageFit.Cover)
        } else {
          Text(review.userName.charAt(0).toUpperCase())
            .fontSize('12fp')
            .fontColor(Color.White)
            .fontWeight(FontWeight.Bold)
            .width('32vp')
            .height('32vp')
            .lineHeight('32vp')
            .borderRadius('16vp')
            .backgroundColor('#EB7142')
            .textAlign(TextAlign.Center)
        }

        Column() {
          Row({ space: '6vp' }) {
            Text(review.userName)
              .fontSize('13fp')
              .fontWeight(FontWeight.Medium)
              .fontColor('#1A1A1A')
            Row({ space: '1vp' }) {
              ForEach([1, 2, 3, 4, 5], (star: number) => {
                Text(star <= review.rating ? '★' : '☆')
                  .fontSize('11fp')
                  .fontColor(star <= review.rating ? '#EB7142' : '#D9D9D9')
              })
            }
          }

          Text(this.formatTime(review.timestamp))
            .fontSize('10fp')
            .fontColor('#BFBFBF')
            .margin({ top: '2vp' })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: '10vp' })

        Blank()

        if (DataService.isLoggedIn() &&
          DataService.currentUser!.id === review.userId) {
          Text('删除')
            .fontSize('11fp')
            .fontColor('#FF4D4F')
            .padding({ left: '6vp', right: '6vp', top: '2vp', bottom: '2vp' })
            .onClick(async () => {
              const ok = await DataService.deleteReview(this.post!.id, review.id);
              if (ok) {
                await this.loadPost();
                promptAction.showToast({ message: '评价已删除', duration: 1500 });
              }
            })
        }
      }
      .width('100%')

      if (review.content.trim() !== '') {
        Text(review.content)
          .fontSize('14fp')
          .fontColor('#333333')
          .lineHeight('20vp')
          .width('100%')
          .margin({ top: '8vp', left: '42vp' })
      }

      Row({ space: '3vp' }) {
        Image(this.likedReviewIds.has(review.id)
          ? $r('app.media.like')
          : $r('app.media.unlike'))
          .width('14vp')
          .height('14vp')
        Text(this.getReviewLikes(review.id).toString())
          .fontSize('11fp')
          .fontColor(this.likedReviewIds.has(review.id) ? '#EB7142' : '#BFBFBF')
      }
      .margin({ top: '8vp' })
      .alignSelf(ItemAlign.End)
      .onClick(() => {
        this.toggleReviewLike(review.id);
      })
    }
    .width('100%')
    .padding({ left: '16vp', right: '16vp', top: '12vp', bottom: '12vp' })
    .border({ width: { bottom: '0.5vp' }, color: '#F5F5F5' })
  }
}

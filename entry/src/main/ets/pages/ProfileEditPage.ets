import { promptAction, router } from '@kit.ArkUI';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { fileIo } from '@kit.CoreFileKit';
import DataService from '../services/DataService';

// 可选口味标签
const TASTE_OPTIONS: string[] = [
  '辣味', '甜食', '清淡', '酸味', '油炸', '烧烤',
  '面食', '米饭', '火锅', '日料', '韩料', '西餐'
];

@Entry
@Component
struct ProfileEditPage {
  @State nickname: string = '';
  @State avatarPath: string = '';
  @State bio: string = '';
  @State department: string = '';
  @State gender: string = '';
  @State selectedTastes: string[] = [];

  aboutToAppear(): void {
    const user = DataService.currentUser;
    if (user) {
      this.nickname = user.nickname;
      this.avatarPath = user.avatar;
      this.bio = user.bio;
      this.department = user.department;
      this.gender = user.gender;
      this.selectedTastes = [...user.tastePreferences];
    }
  }

  build() {
    Column() {
      // 标题栏
      Stack({ alignContent: Alignment.Center }) {
        Text('编辑个人资料')
          .fontSize('14fp')
          .fontWeight(FontWeight.Bold)
          .fontColor('#000000')
          .width('100%')
          .textAlign(TextAlign.Center)
        Row() {
          Image($r('app.media.left'))
            .width('24vp')
            .height('24vp')
            .fillColor('#333')
            .onClick(() => router.back())
          Blank()
          Text('保存')
            .fontSize('15fp')
            .fontColor('#FF7B42')
            .fontWeight(FontWeight.Medium)
            .onClick(() => this.handleSave())
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: '16vp', right: '16vp', top: '12vp', bottom: '12vp' })

      // 头像区域
      Column() {
        Text('点击更换头像')
          .fontSize('14fp')
          .fontColor('#999')
          .margin({ bottom: '10vp' })

        Stack() {
          if (this.avatarPath && this.avatarPath !== '') {
            Image(this.avatarPath)
              .width('88vp')
              .height('88vp')
              .borderRadius('44vp')
              .objectFit(ImageFit.Cover)
          } else {
            Image($r('app.media.default_avatar'))
              .width('88vp')
              .height('88vp')
              .borderRadius('44vp')
              .objectFit(ImageFit.Cover)
          }
          // 覆盖层提示
          Column() {
            Text('点击更换')
              .fontSize('11fp')
              .fontColor(Color.White)
          }
          .width('88vp')
          .height('88vp')
          .borderRadius('44vp')
          .backgroundColor('#66000000')
          .justifyContent(FlexAlign.Center)
          .opacity(this.avatarPath ? 0 : 1)
        }
        .onClick(() => this.pickAvatar())
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .padding({ top: '16vp', bottom: '20vp' })

      // 分割线
      Divider().height('1vp').color('#E5E5E5').width('100%')

      // 昵称
      Column() {
        Row() {
          Text('昵称')
            .fontSize('15fp')
            .fontColor('#333')
            .fontWeight(FontWeight.Medium)
          Blank()
          Text('登录账号：' + DataService.currentUser?.userName)
            .fontSize('11fp')
            .fontColor('#AAA')
        }
        .width('100%')
        .margin({ bottom: '8vp' })

        TextInput({ placeholder: '修改你的昵称...', text: this.nickname })
          .maxLength(12)
          .onChange((v: string) => { this.nickname = v; })
          .height('42vp')
          .fontSize('14fp')
          .backgroundColor(Color.White)
          .borderRadius('8vp')
          .width('100%')
          .padding({ left: '12vp' })
      }
      .width('100%')
      .padding({ left: '16vp', right: '16vp', top: '16vp', bottom: '12vp' })

      // 个性签名
      Column() {
        Row() {
          Text('个性签名')
            .fontSize('15fp')
            .fontColor('#333')
            .fontWeight(FontWeight.Medium)
          Blank()
        }
        .width('100%')
        .margin({ bottom: '8vp' })

        TextInput({ placeholder: '用一句话介绍自己...', text: this.bio })
          .maxLength(60)
          .onChange((v: string) => { this.bio = v; })
          .height('42vp')
          .fontSize('14fp')
          .backgroundColor(Color.White)
          .borderRadius('8vp')
          .width('100%')
          .padding({ left: '12vp' })
      }
      .width('100%')
      .padding({ left: '16vp', right: '16vp', top: '16vp', bottom: '12vp' })

      // 院系/年级
      Column() {
        Row() {
          Text('院系/年级')
            .fontSize('15fp')
            .fontColor('#333')
            .fontWeight(FontWeight.Medium)
          Blank()
        }
        .width('100%')
        .margin({ bottom: '8vp' })

        TextInput({ placeholder: '如：计算机学院 大三', text: this.department })
          .maxLength(30)
          .onChange((v: string) => { this.department = v; })
          .height('42vp')
          .fontSize('14fp')
          .backgroundColor(Color.White)
          .borderRadius('8vp')
          .width('100%')
          .padding({ left: '12vp' })
      }
      .width('100%')
      .padding({ left: '16vp', right: '16vp', top: '12vp', bottom: '12vp' })

      // 性别
      Column() {
        Row() {
          Text('性别')
            .fontSize('15fp')
            .fontColor('#333')
            .fontWeight(FontWeight.Medium)
          Blank()
        }
        .width('100%')
        .margin({ bottom: '8vp' })

        Row({ space: '16vp' }) {
          this.GenderOption('♂ 男', 'male')
          this.GenderOption('♀ 女', 'female')
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: '16vp', right: '16vp', top: '12vp', bottom: '12vp' })

      // 口味偏好
      Column() {
        Row() {
          Text('口味偏好')
            .fontSize('15fp')
            .fontColor('#333')
            .fontWeight(FontWeight.Medium)
          Blank()
          Text(`已选 ${this.selectedTastes.length}`)
            .fontSize('12fp')
            .fontColor('#999')
        }
        .width('100%')
        .margin({ bottom: '10vp' })

        // 标签网格
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
          ForEach(TASTE_OPTIONS, (taste: string) => {
            Text(taste)
              .fontSize('13fp')
              .fontColor(this.selectedTastes.indexOf(taste) >= 0 ? Color.White : '#666')
              .backgroundColor(this.selectedTastes.indexOf(taste) >= 0 ? '#FF7B42' : '#F0F0F0')
              .borderRadius('16vp')
              .padding({ left: '14vp', right: '14vp', top: '6vp', bottom: '6vp' })
              .margin({ right: '8vp', bottom: '8vp' })
              .onClick(() => this.toggleTaste(taste))
          })
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: '16vp', right: '16vp', top: '12vp' })

    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFF9F2')
  }

  toggleTaste(taste: string): void {
    const idx = this.selectedTastes.indexOf(taste);
    if (idx >= 0) {
      this.selectedTastes.splice(idx, 1);
    } else {
      if (this.selectedTastes.length >= 8) {
        promptAction.showToast({ message: '最多选择8个', duration: 1500 });
        return;
      }
      this.selectedTastes.push(taste);
    }
  }

  async pickAvatar(): Promise<void> {
    try {
      const picker = new photoAccessHelper.PhotoViewPicker();
      const result = await picker.select({
        MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE,
        maxSelectNumber: 1
      });
      if (result.photoUris.length > 0) {
        this.avatarPath = result.photoUris[0];
      }
    } catch (err) {
      // 用户取消选择
    }
  }

  @Builder
  GenderOption(label: string, value: string) {
    Text(label)
      .fontSize('16fp')
      .fontColor(this.gender === value ? '#FF7B42' : '#999')
      .fontWeight(this.gender === value ? FontWeight.Bold : FontWeight.Normal)
      .padding({ left: '20vp', right: '20vp', top: '10vp', bottom: '10vp' })
      .backgroundColor(this.gender === value ? '#FFF3ED' : '#F5F5F5')
      .borderRadius('10vp')
      .border({ width: this.gender === value ? '1.5vp' : '1vp', color: this.gender === value ? '#FF7B42' : '#E5E5E5' })
      .layoutWeight(1)
      .textAlign(TextAlign.Center)
      .onClick(() => { this.gender = value; })
  }

  async handleSave(): Promise<void> {
    await DataService.updateProfile(
      this.nickname.trim(),
      this.avatarPath,
      this.bio.trim(),
      this.selectedTastes,
      this.department.trim(),
      this.gender
    );
    promptAction.showToast({ message: '资料已保存', duration: 1500 });
    // 通知 MinePage 刷新用户资料
    AppStorage.setOrCreate('profileVersion', (AppStorage.get<number>('profileVersion') ?? 0) + 1);
    router.back();
  }
}

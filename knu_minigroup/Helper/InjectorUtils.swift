//
//  InjectorUtils.swift
//  knu_minigroup
//
//  Android의 helper.InjectorUtils 대응 — ViewModel에 필요한 Repository를 만들어 넣어준다.
//  DataSource가 페이지 위치, 그룹 키, 리스너를 가지고 있어 화면끼리 섞이지 않도록
//  Repository는 공유하지 않고 매번 새로 만든다.
//

import Foundation

enum InjectorUtils {
    static func provideArticleViewModel(groupId: String, groupKey: String, articleKey: String) -> ArticleViewModel {
        return ArticleViewModel(
            groupId: groupId,
            groupKey: groupKey,
            articleKey: articleKey,
            articleRepository: ArticleRepository(groupId: groupId, key: groupKey),
            replyRepository: ReplyRepository(articleKey: articleKey),
            userRepository: UserRepository()
        )
    }

    static func provideChatListViewModel() -> ChatListViewModel {
        return ChatListViewModel(chatRepository: ChatRepository())
    }

    static func provideChatViewModel(receiver: String, isGroupChat: Bool) -> ChatViewModel {
        return ChatViewModel(
            receiver: receiver,
            isGroupChat: isGroupChat,
            chatRepository: ChatRepository(),
            imageRepository: ImageRepository(),
            fileRepository: FileRepository(),
            notificationRepository: NotificationRepository()
        )
    }

    static func provideCreateArticleViewModel(
        groupId: String,
        groupKey: String,
        articleKey: String? = nil
    ) -> CreateArticleViewModel {
        return CreateArticleViewModel(
            groupId: groupId,
            groupKey: groupKey,
            articleKey: articleKey,
            articleRepository: ArticleRepository(groupId: groupId, key: groupKey)
        )
    }

    static func provideCreateGroupViewModel() -> CreateGroupViewModel {
        return CreateGroupViewModel(groupRepository: GroupRepository())
    }

    static func provideCreateScheduleViewModel(groupKey: String) -> CreateScheduleViewModel {
        return CreateScheduleViewModel(groupKey: groupKey, scheduleRepository: ScheduleRepository())
    }

    static func provideDCShuttleScheduleViewModel() -> DCShuttleScheduleViewModel {
        return DCShuttleScheduleViewModel(scheduleRepository: ScheduleRepository())
    }

    static func provideDaeguSeatViewModel() -> DaeguSeatViewModel {
        return DaeguSeatViewModel(seatRepository: SeatRepository())
    }

    static func provideDefaultSettingViewModel(groupKey: String) -> DefaultSettingViewModel {
        return DefaultSettingViewModel(groupKey: groupKey, groupRepository: GroupRepository())
    }

    static func provideDormMealViewModel(type: DormMealType) -> DormMealViewModel {
        return DormMealViewModel(type: type, mealRepository: MealRepository())
    }

    static func provideFindGroupViewModel() -> FindGroupViewModel {
        return FindGroupViewModel(groupRepository: GroupRepository())
    }

    static func provideGroupInfoViewModel(groupItem: GroupItem, key: String, buttonType: Int) -> GroupInfoViewModel {
        return GroupInfoViewModel(groupItem: groupItem, key: key, buttonType: buttonType, userRepository: UserRepository())
    }

    static func provideLoginViewModel() -> LoginViewModel {
        return LoginViewModel(authRepository: AuthRepository())
    }

    static func provideMainViewModel() -> MainViewModel {
        return MainViewModel(
            groupRepository: GroupRepository(),
            articleRepository: ArticleRepository(),
            nativeAdRepository: NativeAdRepository(),
            authRepository: AuthRepository(),
            appUpdateRepository: AppUpdateRepository()
        )
    }

    static func provideMemberManagementViewModel(groupKey: String) -> MemberManagementViewModel {
        return MemberManagementViewModel(userRepository: UserRepository(groupKey: groupKey))
    }

    static func provideMockTimeTableViewModel() -> MockTimeTableViewModel {
        return MockTimeTableViewModel(timetableRepository: TimetableRepository())
    }

    static func provideNotificationViewModel() -> NotificationViewModel {
        return NotificationViewModel(notificationRepository: NotificationRepository())
    }

    static func provideProfileViewModel() -> ProfileViewModel {
        return ProfileViewModel(profileRepository: ProfileRepository())
    }

    static func provideRequestViewModel() -> RequestViewModel {
        return RequestViewModel(groupRepository: GroupRepository())
    }

    static func provideSCShuttleScheduleViewModel() -> SCShuttleScheduleViewModel {
        return SCShuttleScheduleViewModel(scheduleRepository: ScheduleRepository())
    }

    static func provideSangjuSeatViewModel() -> SangjuSeatViewModel {
        return SangjuSeatViewModel(seatRepository: SeatRepository())
    }

    static func provideSemesterTimeTableViewModel() -> SemesterTimeTableViewModel {
        return SemesterTimeTableViewModel(timetableRepository: TimetableRepository())
    }

    static func provideStudentMealViewModel() -> StudentMealViewModel {
        return StudentMealViewModel(mealRepository: MealRepository())
    }

    static func provideTab1ViewModel(groupId: String, groupKey: String) -> Tab1ViewModel {
        return Tab1ViewModel(
            groupId: groupId,
            groupKey: groupKey,
            articleRepository: ArticleRepository(groupId: groupId, key: groupKey),
            groupRepository: GroupRepository()
        )
    }

    static func provideTab2ViewModel(groupKey: String, isAdmin: Bool) -> Tab2ViewModel {
        return Tab2ViewModel(groupKey: groupKey, isAdmin: isAdmin, scheduleRepository: ScheduleRepository())
    }

    static func provideTab3ViewModel(groupKey: String) -> Tab3ViewModel {
        return Tab3ViewModel(groupKey: groupKey, userRepository: UserRepository(groupKey: groupKey))
    }

    static func provideTab4ViewModel(isAdmin: Bool, groupId: String, key: String) -> Tab4ViewModel {
        return Tab4ViewModel(isAdmin: isAdmin, groupId: groupId, key: key, groupRepository: GroupRepository())
    }

    static func provideUpdateReplyViewModel(articleKey: String, replyKey: String) -> UpdateReplyViewModel {
        return UpdateReplyViewModel(
            articleKey: articleKey,
            replyKey: replyKey,
            replyRepository: ReplyRepository(articleKey: articleKey)
        )
    }

    static func provideUserViewModel(member: MemberItem, groupKey: String) -> UserViewModel {
        return UserViewModel(member: member, userRepository: UserRepository(groupKey: groupKey))
    }

    static func provideYoutubeSearchViewModel() -> YoutubeSearchViewModel {
        return YoutubeSearchViewModel(youTubeRepository: YouTubeRepository())
    }
}

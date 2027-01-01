#import "controller.h"

@implementation CloudController (Output)
- (void)buildOutput {
    [self option:tr(@"流式字幕（关闭后显示音频点阵）",@"Live captions (off shows audio dots)") key:@"livePreview"];
    [self option:tr(@"智能润色",@"Polish text") key:@"polish"];
    [self option:tr(@"自动分段",@"Automatic paragraphs") key:@"paragraph"];
    [self option:tr(@"去除冗余表达",@"Reduce repetition") key:@"reduce"];
    [self option:tr(@"繁体中文输出",@"Traditional Chinese output") key:@"traditional"];
    [self option:tr(@"中英文之间加空格",@"Space between Chinese and English") key:@"spacing"];
    [self.body addArrangedSubview:[self button:tr(@"正则后处理…",@"Regex post-processing…") selector:@selector(editOutputRule:)]];
    [self option:tr(@"保存最近 100 条文字记录",@"Keep last 100 transcripts") key:@"historyEnabled"];
}
@end

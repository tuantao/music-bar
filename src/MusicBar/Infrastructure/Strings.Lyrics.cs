using System.Collections.Generic;

namespace MusicBar.Infrastructure;

public static partial class Strings
{
    /// <summary>The lyrics panel, its search, and romanization.</summary>
    static partial void AddLyrics(Dictionary<string, (string En, string Vi)> d)
    {
        d.Add("Menu_LyricsPanel", ("Whole song's lyrics…", "Lời cả bài…"));

        // What is wrong with a lyric style's header lines (LyricSkinSpec), said so that it can be pasted to an AI as it is.
        d.Add("LyrSkin_AtLine", ("line {0}: {1}", "dòng {0}: {1}"));
        d.Add("LyrSkin_TooFarDown", ("line {0}: the //! lines must be in the first 40 lines of the file", "dòng {0}: các dòng //! phải nằm trong 40 dòng đầu của file"));
        d.Add("LyrSkin_NoLetter", ("a text is marked \"move\", but there is no \"void letter(inout Letter l)\" to move it", "có dòng chữ ghi \"move\" mà chưa có hàm \"void letter(inout Letter l)\" để điều khiển nó"));
        d.Add("LyrSkin_Endless", ("letter() isn't run: \"while\" and \"do\" may never end, use \"for\" with a fixed count", "hàm letter() không được chạy: \"while\" và \"do\" có thể lặp mãi, dùng \"for\" với số lần cố định nhé"));
        d.Add("LyrSkin_NothingMoves", ("there is a letter() but no text line is marked \"move\", so it moves nothing", "có hàm letter() mà chưa dòng chữ nào ghi \"move\" nên nó chưa điều khiển gì"));
        d.Add("LyrSkin_Nothing", ("there is nothing to show: add a \"//! text: line\"", "chưa có gì để hiện: thêm một dòng \"//! text: line\""));
        d.Add("LyrSkin_TextWhat", ("text: say what to show first: line, next, prev, line+2, word, sub, title, artist or \"your words\"", "text: ghi hiện chữ gì trước đã: line, next, prev, line+2, word, sub, title, artist hoặc \"chữ của bạn\""));
        d.Add("LyrSkin_LayerWhat", ("layer: name a .json, .lottie, .svg, .png, .jpg, .webp or .gif file first (no spaces in its name)", "layer: ghi tên file .json, .lottie, .svg, .png, .jpg, .webp hoặc .gif trước (tên không có dấu cách)"));
        d.Add("LyrSkin_LayerShader", ("a layer can be front or back, not shader", "layer chỉ có front hoặc back, không có shader"));
        d.Add("LyrSkin_TooManyTexts", ("at most {0} text lines", "tối đa {0} dòng text"));
        d.Add("LyrSkin_TooManyLayers", ("at most {0} layers", "tối đa {0} layer"));
        d.Add("LyrSkin_Unknown", ("\"{0}\" isn't understood; for example {1}", "không hiểu \"{0}\"; ví dụ {1}"));
        d.Add("LyrSkin_UnknownKey", ("\"{0}\" isn't something this line has", "dòng này không có mục nào tên \"{0}\""));
        d.Add("LyrSkin_UnknownNear", ("\"{0}\" isn't understood, did you mean {1}?", "không hiểu \"{0}\", có phải là {1}?"));
        d.Add("LyrSkin_NotNumber", ("{0}={1}: a number is needed", "{0}={1}: chỗ này cần một con số"));
        d.Add("LyrSkin_NotOneOf", ("{0}={1}: it can be {2}", "{0}={1}: chỉ nhận {2}"));
        d.Add("LyrSkin_BadColor", ("{0}={1}: not a colour (#RRGGBB, #RRGGBBAA, white, black, none, A, B or C)", "{0}={1}: không phải màu (#RRGGBB, #RRGGBBAA, white, black, none, A, B hoặc C)"));
        d.Add("LyrSkin_BadEdge", ("{0}={1}: write it as size,colour, for example 2,#000000", "{0}={1}: ghi theo dạng cỡ,màu, ví dụ 2,#000000"));

        d.Add("LyrP_WindowTitle", ("Lyrics", "Lời bài hát"));
        d.Add("LyrP_Close", ("Close (Esc)", "Đóng (Esc)"));
        d.Add("LyrP_SeekTip", ("Play from this line", "Phát từ dòng này"));
        d.Add("LyrP_Loading", ("Looking for the lyrics…", "Đang tìm lời bài hát…"));
        d.Add("LyrP_Instrumental", ("No words in this one, just enjoy the music.", "Bài này không lời, nghe nhạc thôi."));
        d.Add("LyrP_Error", ("Couldn't reach LRCLIB. Check the connection or the proxy in Settings.", "Không kết nối được LRCLIB. Kiểm tra mạng hoặc proxy trong Cài đặt."));
        d.Add("LyrP_Off", ("Lyrics are turned off in Settings.", "Lời bài hát đang tắt trong Cài đặt."));
        d.Add("LyrP_NotFound", ("No synced lyrics found for this song.", "Không tìm thấy lyrics cho bài này."));
        d.Add("LyrP_SearchOthers", ("Find other lyrics", "Tìm lyrics khác"));
        d.Add("LyrP_Back", ("Back", "Quay lại"));
        d.Add("LyrP_Find", ("Search", "Tìm"));
        d.Add("LyrP_SearchHint", ("Wrong song, or nothing found? Shorten the name and search again.", "Sai bài hoặc không thấy? Rút gọn tên bài rồi tìm lại."));
        d.Add("LyrP_Searching", ("Searching LRCLIB…", "Đang tìm trên LRCLIB…"));
        d.Add("LyrP_SearchFailed", ("The search didn't go through. Try again in a moment.", "Tìm không được, thử lại sau chút nhé."));
        d.Add("LyrP_NoResults", ("Nothing found. Try just the song's name.", "Không thấy gì. Thử chỉ gõ tên bài."));
        d.Add("LyrP_PickOne", ("Pick the right one (✓ = same length as what's playing):", "Chọn bài đúng (✓ = dài bằng bài đang phát):"));
        d.Add("LyrP_Synced", ("Synced", "Chạy theo nhạc"));
        d.Add("LyrP_WordsOnly", ("Words only", "Chỉ có lời"));
        d.Add("LyrP_NoWords", ("No words", "Không lời"));
        d.Add("LyrP_Earlier", ("Lyrics earlier (0.25 s)", "Lyrics sớm hơn (0,25 giây)"));
        d.Add("LyrP_Later", ("Lyrics later (0.25 s)", "Lyrics muộn hơn (0,25 giây)"));
        d.Add("LyrP_OffsetTip", ("Click to reset. Hold a button to keep moving. The scroll wheel over the lyrics on the taskbar moves them too.", "Bấm để đặt lại. Nhấn giữ nút để chỉnh liên tục. Lăn chuột trên lyrics ở taskbar cũng chỉnh được."));
        d.Add("LyrP_InTime", ("On time", "Đúng nhịp"));
        // Plus is later, as the delay of subtitles in a video player.
        d.Add("LyrP_Late", ("Lyrics later +{0} s", "Lời trễ +{0} giây"));
        d.Add("LyrP_Early", ("Lyrics earlier −{0} s", "Lời sớm −{0} giây"));
        d.Add("LyrP_Romanize", ("Romanization", "Phiên âm"));

        d.Add("LyrP_From", ("{0} · lyrics from {1}", "{0} · lời từ {1}"));
        d.Add("LyrP_FromFile", ("your file", "file của bạn"));
        d.Add("LyrP_NetEaseNone", ("NetEase has no synced lyrics for that one. Try another result.", "NetEase không có lời chạy theo nhạc cho bài này. Thử kết quả khác."));
        d.Add("LyrSt_NetEase", ("downloaded from NetEase", "tải từ NetEase"));

        // ---- sharing on LRCLIB
        d.Add("LyrS_Link", ("Share on LRCLIB", "Gửi lên LRCLIB"));
        d.Add("LyrS_Title", ("Share these lyrics on LRCLIB", "Gửi lời này lên LRCLIB"));
        d.Add("LyrS_Intro", ("LRCLIB is the open lyrics library MusicBar uses. Sending your lyrics (or your corrected timing) lets everyone get them. They are public, so only send the right lyrics for the right song.",
            "LRCLIB là kho lời mở MusicBar đang dùng. Gửi lời của bạn (hoặc bản đã chỉnh giờ) lên là ai cũng có. Lời sẽ công khai, nên chỉ gửi lời đúng bài, đúng thời gian."));
        d.Add("LyrS_Song", ("Song", "Tên bài"));
        d.Add("LyrS_Artist", ("Artist", "Ca sĩ"));
        d.Add("LyrS_Album", ("Album (leave empty if unsure)", "Album (không rõ thì để trống)"));
        d.Add("LyrS_Facts", ("{0} timed lines · length {1}", "{0} dòng có thời gian · dài {1}"));
        d.Add("LyrS_FactsOffset", ("{0} timed lines · length {1} · your correction ({2}) is folded into the times", "{0} dòng có thời gian · dài {1} · phần bạn chỉnh ({2}) đã được tính vào thời gian"));
        d.Add("LyrS_Send", ("Send", "Gửi"));
        d.Add("LyrS_Stage_challenge", ("Asking LRCLIB…", "Đang hỏi LRCLIB…"));
        d.Add("LyrS_Stage_solving", ("Solving LRCLIB's anti-spam puzzle (a few seconds)…", "Đang giải bài toán chống spam của LRCLIB (vài giây)…"));
        d.Add("LyrS_Stage_sending", ("Sending…", "Đang gửi…"));
        d.Add("LyrS_Done", ("Sent, thank you! LRCLIB may take up to a day to show the new version everywhere.", "Gửi xong, cảm ơn bạn! LRCLIB có thể mất tới 1 ngày để bản mới hiện ở mọi nơi."));
        d.Add("LyrS_Failed", ("LRCLIB didn't take it. Check the connection and try again later.", "LRCLIB chưa nhận. Kiểm tra mạng rồi thử lại sau nhé."));
        d.Add("LyrS_Refused", ("LRCLIB refused it: {0}", "LRCLIB không nhận: {0}"));
        d.Add("LyrS_NeedName", ("Fill in the song and the artist.", "Điền tên bài và ca sĩ."));
        d.Add("LyrS_NeedLength", ("The song's length isn't known; play it in a player that reports it.", "Chưa biết độ dài bài; phát bài bằng trình phát có báo độ dài."));
        d.Add("LyrS_TooFew", ("Too few timed lines to be the whole song.", "Ít dòng có thời gian quá, chưa giống cả bài."));
        d.Add("LyrS_TooLong", ("Some lines start after the song ends: the lyrics don't fit this recording.", "Có dòng bắt đầu sau khi bài đã hết: lời không khớp bản này."));

        d.Add("Opt_Roman_Off", ("Off", "Tắt"));
        d.Add("Opt_Roman_Below", ("Under each line", "Dưới mỗi dòng"));
        d.Add("Opt_Roman_Replace", ("Instead of the line", "Thay cho lời gốc"));
    }
}

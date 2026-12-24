//! name: Phụ đề phim
//! author: MusicBar
//! kind: lyrics
//! description: Mở đầu có tên phim, rồi lời hiện từng con chữ như phụ đề phim điện ảnh
//! stage: 1100x104 center

// Trước câu đầu tiên là bảng tên phim: tên bài, một nét trang trí (SVG), tên ca sĩ.
//! text: title show=start y=72 size=32 font=Playfair-Display weight=700 color=#F6E7C1 outline=1.6,#120D08 spacing=2 in=fade,0.9,char out=fade,0.3,all shadow=0,2,7,#000000CC
//! layer: net.svg show=start y=42 size=14
//! text: artist show=start y=20 size=13 font=Playfair-Display weight=600 case=upper color=#F6E7C1 outline=1.2,#120D08C0 spacing=4 in=fade,1.2,all out=fade,0.3,all shadow=0,1,4,#000000CC
// Lúc nhạc dạo.
//! text: "♪" show=break y=60 size=26 color=#F6E7C1 outline=1.6,#120D08 wave=3,2.4 shadow=0,2,6,#000000CC
//! layer: net.svg show=break y=34 size=14

//! text: line y=62 size=34 font=Playfair-Display weight=600 color=#D9D3C6 sung=#FFF1C9 outline=1.8,#120D08 spacing=0.6 shadow=0,2,7,#000000CC sing=char in=fade,0.5,char out=fade,0.35,all
//! text: next show=singing y=20 size=16 font=Lora weight=500 italic color=#EBDDBB outline=1.4,#120D08C0 opacity=0.75 shadow=0,1,4,#000000AA in=fade,0.6,all

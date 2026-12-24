//! name: Bóng nhảy
//! author: MusicBar
//! kind: lyrics
//! description: Quả bóng mặt cười nhảy qua từng chữ, hát tới đâu nảy tới đó
//! stage: 1000x112 center

// Kiểu này không có code: chữ và quả bóng đều là khai báo. Bóng nằm ở bong-nhay\bong.json (Lottie),
// mỗi lần đáp xuống một chữ thì hoạt hình chạy lại từ đầu, nên nó nhún theo từng chữ.
//! text: line y=36 size=36 font=Quicksand weight=700 color=white sung=#FFC2B8 now=#FF8A80 outline=3,#2A1230 shadow=0,2.5,4,#00000088 sing=word jump=-3 in=rise,0.3,word
//! layer: bong.json follow=word y=-3 size=42 hop=22 restart=word loop=no

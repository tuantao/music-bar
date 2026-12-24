//! name: Cây rơi chữ
//! author: MusicBar
//! kind: lyrics
//! description: Chữ kết trên cành đào, hát tới chữ nào thì chữ đó rời cành rơi xuống
//! stage: 1000x200 center

// Cây là ba hình SVG đứng yên, hai lớp hoa phía trước đung đưa lệch nhịp nhau; cánh hoa rơi là một Lottie nhỏ.
//! layer: cay.svg back y=100 size=200
//! layer: hoa-1.svg back y=100 size=200 bob=1.4,4.6
//! layer: hoa-2.svg back y=100 size=200 bob=-1.2,3.7
//! layer: canh-hoa.json back y=100 size=200

// Chữ cũng không cần code:
//   from=chỗ trên cành (x, độ cao, tỏa ngang, tỏa dọc, cỡ chữ lúc còn ở trên đó)
//   hang=2: chữ kết sẵn trên cành từ 2 giây trước khi tới câu
//   in=fall,1.2,sung,char: từng chữ chao xuống như lá, chạm chỗ đúng lúc được hát
//   out=fall: hết câu thì rơi nốt xuống sau taskbar
//! text: line y=30 size=36 font=Quicksand weight=700 color=white sung=#FFB3CB now=#FFE1EA outline=3,#4A1430 shadow=0,2.5,4,#00000088 sing=char in=fall,1.2,sung,char from=0.54,118,370,13,0.68 hang=2 out=fall,0.6,word

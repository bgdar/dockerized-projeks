

### Requirement


> Menggunakan Image redroid/redroid asly dari `Docker Hub`

> Untuk mencoba menjalaakn android bisa pakai script ke android web scrcpy


### 


```bahs 

```



### Running Web Browser 

jika menjalaan menggunkan web scrcpy : 
1. buka perambabn web ( berdasarkan script di `localhost:5555` )
2. silahkan pilih android yang jalan , di situ akan terlihat beberapa andorid yang hidup



### Running Desktop 

jalankan langsung di mana android container jalan (berdasarkan script di localhost:5555)

```bash 
 scrcpy -s localhost:5555 --no-audio --max-fps=15 --video-bit-rate=1M
```



package com.unmillondeanuncios.app;

import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.zip.*;

/** Bounded reader for UMA-Draft v1 ZIPs. Entry names are references, never destination paths. */
final class DraftArchive {
    static final int MAX_MANIFEST=262_144,MAX_ENTRIES=13;
    static final long MAX_MEDIA=25_000_000L,MAX_TOTAL=100_000_000L,MAX_ARCHIVE=101_000_000L;
    static final class Media {
        final String file,type,sha256;final long bytes;
        Media(String file,String type,long bytes,String sha256)throws IOException{
            if(file==null||!file.matches("media/[1-9][0-9]?-[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}\\.[A-Za-z0-9]{1,10}"))throw bad();
            if(bytes<1||bytes>MAX_MEDIA||sha256==null||!sha256.matches("[a-f0-9]{64}"))throw bad();
            if(!Arrays.asList("image/jpeg","image/png","image/gif","image/webp","image/heic","image/heif","image/avif","video/mp4","video/quicktime","video/3gpp","video/webm").contains(type))throw bad();
            this.file=file;this.type=type;this.bytes=bytes;this.sha256=sha256;
        }
    }
    interface Handler {
        List<Media> manifest(byte[] json)throws Exception;
        /** Must consume the stream. No durable draft may be committed before read() returns. */
        void media(Media item,InputStream input)throws Exception;
    }
    private static IOException bad(){return new IOException("invalid draft archive");}
    private static final class Observed extends FilterInputStream {
        final byte[] tail=new byte[65557];long count;
        Observed(InputStream in){super(in);}
        private void add(byte[] b,int off,int length)throws IOException{
            if(count+length>MAX_ARCHIVE)throw bad();long end=count+length;int keep=Math.min(length,tail.length),start=(int)((end-keep)%tail.length),first=Math.min(keep,tail.length-start);
            System.arraycopy(b,off+length-keep,tail,start,first);if(first<keep)System.arraycopy(b,off+length-keep+first,tail,0,keep-first);count=end;
        }
        @Override public int read()throws IOException{byte[] one=new byte[1];int n=read(one,0,1);return n<0?-1:one[0]&255;}
        @Override public int read(byte[] b,int off,int len)throws IOException{int n=in.read(b,off,len);if(n>0)add(b,off,n);return n;}
        byte[] end(){int size=(int)Math.min(count,tail.length);byte[] out=new byte[size];long start=count-size;for(int i=0;i<size;i++)out[i]=tail[(int)((start+i)%tail.length)];return out;}
    }
    private static final class EntryInput extends FilterInputStream {
        final long limit;long count;final byte[] head=new byte[64];int header;final java.security.MessageDigest hash;
        EntryInput(InputStream input,long limit)throws java.security.NoSuchAlgorithmException{super(input);this.limit=limit;hash=java.security.MessageDigest.getInstance("SHA-256");}
        private void observe(byte[] b,int off,int n)throws IOException{if(n<0)return;if((count+=n)>limit)throw bad();hash.update(b,off,n);int keep=Math.min(n,head.length-header);System.arraycopy(b,off,head,header,keep);header+=keep;}
        @Override public int read()throws IOException{byte[] one=new byte[1];int n=read(one,0,1);return n<0?-1:one[0]&255;}
        @Override public int read(byte[] b,int off,int len)throws IOException{int n=in.read(b,off,len);observe(b,off,n);return n;}
        @Override public void close(){} // Handler cannot close the archive.
    }
    static void read(InputStream source,Handler handler)throws Exception{
        Observed raw=new Observed(source);Map<String,ZipEntry> seen=new LinkedHashMap<>();Map<String,Media> expected=new LinkedHashMap<>();long total=0;
        try(ZipInputStream zip=new ZipInputStream(raw,StandardCharsets.UTF_8)){
            ZipEntry first=zip.getNextEntry();if(first==null||!"draft.json".equals(first.getName())||first.isDirectory())throw bad();
            EntryInput json=new EntryInput(zip,MAX_MANIFEST);ByteArrayOutputStream bytes=new ByteArrayOutputStream();byte[] block=new byte[65536];int n;
            while((n=json.read(block))!=-1)bytes.write(block,0,n);zip.closeEntry();seen.put(first.getName(),first);checkJsonDepth(bytes.toByteArray());
            List<Media> files=handler.manifest(bytes.toByteArray());if(files==null||files.size()>12)throw bad();
            for(Media item:files){if(item==null||expected.put(item.file,item)!=null||(total+=item.bytes)>MAX_TOTAL)throw bad();}
            ZipEntry entry;
            while((entry=zip.getNextEntry())!=null){
                if(entry.isDirectory()||seen.size()>=MAX_ENTRIES||seen.containsKey(entry.getName()))throw bad();
                Media item=expected.get(entry.getName());if(item==null)throw bad();
                EntryInput media=new EntryInput(zip,item.bytes);handler.media(item,media);
                if(media.read()!=-1||media.count!=item.bytes||!signature(item.type,media.head,media.header,item.bytes)||!item.sha256.equals(hex(media.hash.digest())))throw bad();
                zip.closeEntry();seen.put(entry.getName(),entry);
            }
            if(seen.size()!=expected.size()+1)throw bad();
            // ZipInputStream alone accepts a truncated archive without its central directory.
            // Drain the raw source and verify the complete central directory and terminal record.
            while(raw.read(block)!=-1){}verifyDirectory(raw.end(),raw.count,seen);
        }
    }
    static String hex(byte[] bytes){StringBuilder text=new StringBuilder();for(byte b:bytes)text.append(Character.forDigit((b&255)>>>4,16)).append(Character.forDigit(b&15,16));return text.toString();}
    private static void checkJsonDepth(byte[] text)throws IOException{
        int depth=0;boolean string=false,escape=false;for(byte value:text){int c=value&255;
            if(string){if(escape)escape=false;else if(c=='\\')escape=true;else if(c=='"')string=false;}
            else if(c=='"')string=true;else if(c=='{'||c=='['){if(++depth>16)throw bad();}else if(c=='}'||c==']'){if(--depth<0)throw bad();}
        }if(string||depth!=0)throw bad();
    }
    private static int u16(byte[] b,int p){return (b[p]&255)|((b[p+1]&255)<<8);}
    private static long u32(byte[] b,int p){return (u16(b,p)&65535L)|((long)u16(b,p+2)<<16);}
    private static void verifyDirectory(byte[] tail,long size,Map<String,ZipEntry> entries)throws IOException{
        int end=tail.length-22;if(end<0||u32(tail,end)!=0x06054b50L||u16(tail,end+20)!=0)throw bad();
        if(u16(tail,end+4)!=0||u16(tail,end+6)!=0||u16(tail,end+8)!=entries.size()||u16(tail,end+10)!=entries.size())throw bad();
        long length=u32(tail,end+12),offset=u32(tail,end+16);if(length>32768||offset+length!=size-22||length>end)throw bad();
        int position=end-(int)length;Set<String> names=new HashSet<>();
        while(position<end){
            if(position+46>end||u32(tail,position)!=0x02014b50L||(u16(tail,position+8)&1)!=0)throw bad();
            int name=u16(tail,position+28),extra=u16(tail,position+30),comment=u16(tail,position+32),next=position+46+name+extra+comment;
            if(name<1||name>160||next>end||u16(tail,position+34)!=0)throw bad();
            String path=new String(tail,position+46,name,StandardCharsets.UTF_8);ZipEntry entry=entries.get(path);
            int unix=(int)(u32(tail,position+38)>>>16);if((unix&0170000)==0120000)throw bad();
            if(entry==null||!names.add(path)||u32(tail,position+16)!=entry.getCrc()||u32(tail,position+24)!=entry.getSize()||u32(tail,position+20)!=entry.getCompressedSize()||u32(tail,position+42)>=offset)throw bad();
            position=next;
        }
        if(position!=end||names.size()!=entries.size())throw bad();
    }
    static boolean signature(String mime,byte[] b,int n,long size){
        if(n<12)return false;
        switch(mime){
            case "image/jpeg":return (b[0]&255)==255&&(b[1]&255)==216&&(b[2]&255)==255;
            case "image/png":return Arrays.equals(Arrays.copyOf(b,8),new byte[]{(byte)137,80,78,71,13,10,26,10});
            case "image/gif":return ascii(b,0,6).equals("GIF87a")||ascii(b,0,6).equals("GIF89a");
            case "image/webp":return ascii(b,0,4).equals("RIFF")&&ascii(b,8,4).equals("WEBP")&&u32(b,4)+8==size;
            case "video/webm":return (b[0]&255)==26&&(b[1]&255)==69&&(b[2]&255)==223&&(b[3]&255)==163;
            default:
                if(!ascii(b,4,4).equals("ftyp"))return false;
                long box=((b[0]&255L)<<24)|((b[1]&255L)<<16)|((b[2]&255L)<<8)|(b[3]&255L);if(box<16||box>size||box>4096)return false;
                String brand=ascii(b,8,4);
                if(mime.equals("image/heic")||mime.equals("image/heif"))return Arrays.asList("heic","heix","hevc","hevx","mif1","msf1").contains(brand);
                if(mime.equals("image/avif"))return brand.equals("avif")||brand.equals("avis");
                if(mime.equals("video/3gpp"))return brand.startsWith("3g");
                if(mime.equals("video/quicktime"))return brand.equals("qt  ");
                return mime.equals("video/mp4")&&Arrays.asList("isom","iso2","iso3","iso4","iso5","iso6","mp41","mp42","avc1","M4V ","MSNV","dash").contains(brand);
        }
    }
    private static String ascii(byte[] b,int offset,int length){return new String(b,offset,length,StandardCharsets.US_ASCII);}
    private DraftArchive(){}
}

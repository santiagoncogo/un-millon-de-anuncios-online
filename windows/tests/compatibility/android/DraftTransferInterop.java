package com.unmillondeanuncios.app;

import java.io.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.security.MessageDigest;
import java.util.*;
import java.util.regex.*;
import java.util.zip.*;

/** Test adapter only. DraftArchive and DraftFields beside this file are unchanged production code. */
public final class DraftTransferInterop {
    static final byte[] PNG=Base64.getDecoder().decode("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=");
    static final String OLD_ID="11111111-1111-4111-8111-111111111111";
    static String sha()throws Exception{return DraftArchive.hex(MessageDigest.getInstance("SHA-256").digest(PNG));}
    static void require(boolean ok,String message){if(!ok)throw new AssertionError(message);}
    static void write(Path target)throws Exception{
        String id="22222222-2222-4222-8222-222222222222",file="media/1-"+id+".png";
        String item="{\"id\":\""+id+"\",\"type\":\"image/png\",\"bytes\":"+PNG.length+",\"sha256\":\""+sha()+"\",\"file\":\""+file+"\"}";
        String text="{\"format\":\"UMA-Draft\",\"formatVersion\":1,\"draft\":{\"id\":\""+OLD_ID+"\",\"title\":\"Anuncio de Malabo — 中文 العربية\",\"description\":\"Copia de prueba\",\"state\":\"received\",\"cookie\":\"SECRET\",\"receipt\":{\"post_id\":99},\"formFields\":{\"title\":\"Anuncio de Malabo — 中文 العربية\",\"content\":\"Copia de prueba\",\"mv_accept_responsibility\":\"1\",\"_wpnonce\":\"SECRET\"}},\"files\":["+item+"]}";
        try(ZipOutputStream zip=new ZipOutputStream(Files.newOutputStream(target))){
            zip.putNextEntry(new ZipEntry("draft.json"));zip.write(text.getBytes(StandardCharsets.UTF_8));zip.closeEntry();
            zip.putNextEntry(new ZipEntry(file));zip.write(PNG);zip.closeEntry();
        }
    }
    static void read(Path file)throws Exception{
        final int[] count={0};
        try(InputStream source=Files.newInputStream(file)){
            DraftArchive.read(source,new DraftArchive.Handler(){
                public List<DraftArchive.Media> manifest(byte[] bytes)throws Exception{
                    String text=new String(bytes,StandardCharsets.UTF_8);
                    require(text.contains("\"format\":\"UMA-Draft\"")&&text.contains("\"formatVersion\":1"),"Format");
                    require(text.contains("Anuncio de Malabo — 中文 العربية"),"Unicode title");
                    require(text.contains("\"mv_accept_responsibility\":\"\""),"Consent cleared");
                    for(String forbidden:List.of("SECRET","cookie","_wpnonce","receipt","received",OLD_ID))require(!text.contains(forbidden),"Inherited private state: "+forbidden);
                    Matcher paths=Pattern.compile("media/1-[a-f0-9-]{36}\\.png").matcher(text);
                    require(paths.find(),"Media reference");String path=paths.group();while(paths.find())require(path.equals(paths.group()),"Consistent references");
                    return List.of(new DraftArchive.Media(path,"image/png",PNG.length,sha()));
                }
                public void media(DraftArchive.Media item,InputStream stream)throws Exception{
                    require(Arrays.equals(stream.readAllBytes(),PNG),"Identical media bytes");count[0]++;
                }
            });
        }
        require(count[0]==1,"Exactly one media");
        Map<String,String> clean=DraftFields.clean(Map.of("title","Prueba","cookie","SECRET","mv_accept_responsibility","1"),DraftFields.FORM);
        require(!clean.containsKey("cookie")&&"".equals(clean.get("mv_accept_responsibility")),"Production field allowlist");
    }
    public static void main(String[] args)throws Exception{
        if(args.length!=2)throw new IllegalArgumentException("write|read archive.zip");
        if("write".equals(args[0]))write(Path.of(args[1]));else if("read".equals(args[0]))read(Path.of(args[1]));else throw new IllegalArgumentException(args[0]);
        System.out.println("ANDROID_PRODUCTION_ARCHIVE_"+args[0].toUpperCase(Locale.ROOT)+"_OK");
    }
}

package org.alchemy.oodialog;
import javax.sound.sampled.*;
import java.io.*;
import java.util.*;
import static org.alchemy.oodialog.RendererTest.*;

/** Sound (dev32).  With a sound device it plays, loops and stops; without one it must say so, not claim success.
    Architecture: Tom Dyer.  Coding: Claude (Opus 5.6).  1 Jan 2027.  CPL 1.0. */
public final class SoundTest {
    static int checks;
    static void same(Object got,Object want){checks++;if(!Objects.equals(got,want))throw new AssertionError("expected ["+want+"] got ["+got+"]");}
    static String wav(AudioFormat f,int frames)throws Exception{
        ByteArrayOutputStream o=new ByteArrayOutputStream();AudioSystem.write(new AudioInputStream(new ByteArrayInputStream(new byte[frames*f.getFrameSize()]),f,frames),AudioFileFormat.Type.WAVE,o);
        return "data:audio/wav;base64,"+Base64.getEncoder().encodeToString(o.toByteArray());
    }
    public static void main(String[] args)throws Exception{
        AudioFormat f=new AudioFormat(22050,16,2,true,false);
        boolean device;try{SourceDataLine c=(SourceDataLine)AudioSystem.getLine(new DataLine.Info(SourceDataLine.class,f));c.open(f);c.close();device=true;}catch(Exception e){device=false;}
        try(SwingRenderer r=new SwingRenderer(true)){
            same(act(r,"soundLoad","a",wav(f,11025)),"500");same(act(r,"soundLoad","b",wav(new AudioFormat(8000,8,1,false,false),8000)),"1000");
            for(String bad:new String[]{"","data:audio/wav;base64,","data:audio/wav;base64,UklGRnh4eHhXQVZF","data:audio/wav;base64,***"})same(act(r,"soundLoad","c",bad),"0");
            same(act(r,"soundPlay","c","1","0","0"),"0");same(act(r,"soundPlay","nosuch","1","0","0"),"0");
            String yes=device?"1":"0";
            same(act(r,"soundPlay","a","1","0","1"),yes);same(act(r,"soundPlay","a","0.2","-1","1"),yes);same(act(r,"soundPlay","b","0","0","0"),yes);
            same(act(r,"soundCount","a"),device?"2":"0");Thread.sleep(700);same(act(r,"soundCount","a"),device?"2":"0");
            same(act(r,"soundStop","a"),"1");same(act(r,"soundCount","a"),"0");
            for(int i=0;i<40&&!act(r,"soundCount","b").equals("0");i++)Thread.sleep(50);same(act(r,"soundCount","b"),"0");
            // a new sound must not wait for the end of the one before
            long t=System.nanoTime();for(int i=0;i<5;i++){same(act(r,"soundPlay","b","1","0","0"),yes);same(act(r,"soundStop","b"),"1");}
            same((System.nanoTime()-t)/1_000_000<1000,true);
            same(act(r,"soundStop",""),"1");
        }
        System.out.println("PASS "+checks+" sound assertions ("+(device?"with":"without")+" a sound device)");
    }
}

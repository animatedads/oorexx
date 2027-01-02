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
    /** the samples that reach the line (dev33): pan, sum, loop, end and every WAV format, with no sound device needed */
    static String url(AudioFormat f,byte[] data)throws Exception{
        ByteArrayOutputStream o=new ByteArrayOutputStream();AudioSystem.write(new AudioInputStream(new ByteArrayInputStream(data),f,data.length/f.getFrameSize()),AudioFileFormat.Type.WAVE,o);
        return "data:audio/wav;base64,"+Base64.getEncoder().encodeToString(o.toByteArray());
    }
    static short[] block(Sounds s,int frames){byte[] b=new byte[frames*4];s.block(b);short[] v=new short[frames*2];java.nio.ByteBuffer.wrap(b).order(java.nio.ByteOrder.LITTLE_ENDIAN).asShortBuffer().get(v);return v;}
    static void near(int got,double want){checks++;if(Math.abs(got-want*32767)>300)throw new AssertionError("expected about ["+want*32767+"] got ["+got+"]");}
    static byte[] half(int bits,int frames){byte[] d=new byte[frames*bits/8];for(int i=0;i<frames;i++){if(bits==8)d[i]=(byte)192;else d[(i+1)*bits/8-1]=0x40;}return d;}
    static void mixing()throws Exception{
        Sounds s=new Sounds();
        for(int bits:new int[]{8,16,24,32}){                                     // half of full level in each size
            same(s.load("h"+bits,url(new AudioFormat(44100,bits,1,bits!=8,false),half(bits,441))),"10");
            s.add("h"+bits,1,0,false);short[] v=block(s,441);near(v[0],0.5);near(v[1],0.5);near(v[881],0.5);same(s.count("h"+bits),"0");near(block(s,10)[0],0);
        }
        s.add("h16",1,-1,false);short[] v=block(s,441);near(v[100],0.5);near(v[101],0);
        s.add("h16",1,1,false);v=block(s,441);near(v[100],0);near(v[101],0.5);
        s.add("h16",0.5,0,false);s.add("h16",0.5,-1,false);same(s.count("h16"),"2");v=block(s,441);near(v[100],0.5);near(v[101],0.25);   // two at once add up
        for(int i=0;i<4;i++)s.add("h16",1,0,false);near(block(s,441)[100],1);                                                       // and are held at full level
        s.add("h16",1,0,true);v=block(s,2000);near(v[0],0.5);near(v[3999],0.5);same(s.count("h16"),"1");                             // a loop goes on without a gap
        s.stop("h16");near(block(s,10)[0],0);
        same(s.load("slow",url(new AudioFormat(11025,16,1,true,false),half(16,1102))),"100");s.add("slow",1,0,false);                // another rate keeps its length
        v=block(s,4400);near(v[8799],0.5);v=block(s,441);near(v[881],0);
    }
    public static void main(String[] args)throws Exception{
        mixing();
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

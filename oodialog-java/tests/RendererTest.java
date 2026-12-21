package org.alchemy.oodialog;
import java.util.Arrays;

public final class RendererTest {
    private static int checked;
    static void eq(String got,String expected) {
        checked++;
        if(!got.equals(expected))throw new AssertionError("expected ["+expected+"], got ["+got+"]");
    }
    static String rec(String... args){return SwingRenderer.pack(args);}
    static String act(SwingRenderer r,String name,String... args){return r.renderCall(name,rec(args));}
    static String op(SwingRenderer r,String key,String id,String name,String... args){
        String[] p=new String[args.length+3];p[0]=key;p[1]=id;p[2]=name;
        System.arraycopy(args,0,p,3,args.length);
        return act(r,"op",p);
    }
    static String msg(SwingRenderer r,String id,int n,int w,int l){return act(r,"msg","1",id,""+n,""+w,""+l);}
    static String ctl(String kind,String id,String text,String opts){return rec("kind",kind,"id",id,"x","4","y","5","cx","60","cy","12","text",text,"opts",opts);}
    static String spec(String key){return rec("key",key,"cx","200","cy","90","x","5","y","8","title","Test","fontName","Dialog","fontSize","8");}
    public static void main(String[] args){
        try(SwingRenderer r=new SwingRenderer(true)){
            String text="Rexx = ñ 😀\u001d\u001e\u001f";
            eq(Arrays.toString(SwingRenderer.unpack(rec(""," ",text))),Arrays.toString(new String[]{""," ",text}));
            String size=act(r,"create",spec("1"),ctl("STATIC","-1","Name",""),ctl("EDIT","101","Tom",""),ctl("BUTTON","103","&Greet","DEFAULT"),ctl("CHECK","104","Check",""),ctl("LIST","105","","SORT"),ctl("COMBO","106","","DROPDOWNLIST"),ctl("PROGRESS","107","",""));
            eq(""+size.split(" ").length,"4");
            eq(op(r,"1","0","getText"),"Test");
            eq(op(r,"1","101","getText"),"Tom");
            eq(op(r,"1","101","setText",text),"1");eq(op(r,"1","101","getText"),text);
            eq(msg(r,"101",0xB1,0,4),"1");eq(op(r,"1","101","sel"),"1 5");
            eq(op(r,"1","101","replaceSel","Java"),"1");
            eq(op(r,"1","101","getText"),"Java"+text.substring(4));
            eq(act(r,"sub","1","101","768"),"1");
            eq(op(r,"1","101","setText","A"),"1");
            eq(r.pollEvent("0"),"1\u001fCMD\u001f101\u001f768\u001f");
            eq(msg(r,"103",0xF5,0,0),"0");
            eq(r.pollEvent("10"),"1\u001fCMD\u001f103\u001f0\u001f");
            eq(msg(r,"104",0xF1,1,0),"0");eq(msg(r,"104",0xF0,0,0),"1");
            eq(op(r,"1","104","enable","0"),"1");eq(op(r,"1","104","isEnabled"),"0");
            eq(op(r,"1","105","add","Z"),"0");eq(op(r,"1","105","add","A"),"0");
            eq(op(r,"1","105","itemText","1"),"Z");eq(msg(r,"105",0x18B,0,0),"2");
            eq(op(r,"1","105","find","z","-1","1"),"1");
            eq(msg(r,"105",0x186,1,0),"1");eq(op(r,"1","105","getText"),"Z");eq(op(r,"1","105","selItems"),"2");
            eq(op(r,"1","106","add","One"),"0");eq(op(r,"1","106","add","Two"),"1");
            eq(msg(r,"106",0x147,0,0),"-1");eq(msg(r,"106",0x14E,1,0),"1");eq(op(r,"1","106","getText"),"Two");
            eq(msg(r,"107",0x406,0,200),"0");eq(msg(r,"107",0x402,100,0),"0");eq(msg(r,"107",0x403,30,0),"100");eq(msg(r,"107",0x408,0,0),"130");
            eq(act(r,"show","1","NORMAL"),"1");eq(op(r,"1","0","isVisible"),"1");
            eq(act(r,"addControl","1",ctl("BUTTON","111","Dynamic","")),"1");eq(op(r,"1","111","exists"),"1");
            eq(op(r,"1","999","exists"),"0");
            eq(r.pollEvent("5"),"");
            boolean threw=false;try{op(r,"1","0","unsupported");}catch(UnsupportedOperationException e){threw=true;}eq(""+threw,"true");
            threw=false;try{act(r,"create",spec("2"),ctl("NOT_A_CONTROL","2","",""));}catch(UnsupportedOperationException e){threw=true;}eq(""+threw,"true");
            eq(act(r,"destroy","2"),"0");
            eq(msg(r,"103",0xF5,0,0),"0");eq(act(r,"destroy","1"),"1");eq(r.pollEvent("0"),"");eq(act(r,"destroy","1"),"0");
            eq(""+act(r,"create",spec("1"),ctl("BUTTON","1","OK","")).split(" ").length,"4");
            eq(act(r,"destroy","1"),"1");
        }
        System.out.println("PASS "+checked+" Swing renderer assertions");
    }
}

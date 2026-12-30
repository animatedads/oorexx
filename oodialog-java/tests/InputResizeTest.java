package org.alchemy.oodialog;

import javax.swing.*;
import java.awt.*;
import java.awt.event.*;
import static org.alchemy.oodialog.RendererTest.*;

public final class InputResizeTest {
    static final String FS="\u001f";
    static int count;
    static void check(boolean ok,String why){count++;if(!ok)throw new AssertionError(why);}
    static void same(String a,String b){check(a.equals(b),"expected ["+b+"] got ["+a+"]");}
    static String event(String... fields){return String.join(FS,fields);}
    static void sub(SwingRenderer r,String id,String code){same(act(r,"sub","1",id,code),"1");}
    static KeyEvent key(Component c,int type,int mods,int vk){return new KeyEvent(c,type,123,mods,vk,KeyEvent.CHAR_UNDEFINED);}
    static MouseEvent mouse(Component c,int type,int mods,int button,int clicks,int x,int y,int sx,int sy){return new MouseEvent(c,type,123,mods,x,y,sx,sy,clicks,false,button);}
    static String field(String type,String edge,int id){return "[\""+type+"\",\""+edge+"\","+id+"]";}
    static String edges(String... x){return "["+String.join(",",x)+"]";}
    static String geometrySpec(){
        String defaults=edges(field("S","LEFT",0),field("S","TOP",0),field("ML","LEFT",0),field("MT","TOP",0));
        String one=edges("10",field("S","LEFT",0),field("S","TOP",0),field("S","RIGHT",0),field("S","BOTTOM",0));
        String two=edges("11",field("S","RIGHT",10),field("S","BOTTOM",10),field("ML","LEFT",0),field("MT","TOP",0));
        String three=edges("12",field("P","LEFT",0),field("P","TOP",0),field("P","RIGHT",0),field("P","BOTTOM",0));
        return "{\"def\":"+defaults+",\"ctrls\":"+edges(one,two,three)+",\"min\":\"initial\",\"max\":null,\"ended\":1}";
    }
    static String ctlAt(String type,String id,String text,String x,String y,String w,String h){return rec("kind",type,"id",id,"x",x,"y",y,"cx",w,"cy",h,"text",text,"opts","");}
    static void drain(SwingRenderer r){while(!r.pollEvent("0").isEmpty()){}}
    public static void main(String[] args)throws Exception{
        try(SwingRenderer r=new SwingRenderer(true)){
            int[] size=new int[2];Rectangle[] before=new Rectangle[4];
            SwingUtilities.invokeAndWait(()->{
                act(r,"create",spec("1"),ctlAt("EDIT","10","","4","5","60","12"),ctlAt("BUTTON","11","Push","80","20","50","12"),
                    ctlAt("TRACKBAR","12","","4","55","60","12"),ctlAt("STATIC","13","Fixed","4","75","30","10"));
                act(r,"show","1","NORMAL");
                JComponent panel=r.componentForTest("1","0"),edit=r.componentForTest("1","10"),button=r.componentForTest("1","11");
                size[0]=panel.getWidth();size[1]=panel.getHeight();
                for(int i=0;i<4;i++)before[i]=r.componentForTest("1",""+(10+i)).getBounds();
                sub(r,"0","KEY");sub(r,"0","HELP");sub(r,"12","TRACK");
                check(!r.routeKey(key(edit,KeyEvent.KEY_PRESSED,InputEvent.CTRL_DOWN_MASK,KeyEvent.VK_X)),"ordinary key not swallowed");
                same(act(r,"keyDown","88"),"1");same(act(r,"keyDown","17"),"1");
                r.routeKey(key(edit,KeyEvent.KEY_RELEASED,0,KeyEvent.VK_X));
                same(act(r,"keyDown","88"),"0");same(act(r,"keyDown","17"),"0");
                check(r.routeKey(key(edit,KeyEvent.KEY_PRESSED,0,KeyEvent.VK_F1)),"help intercepted");
                check(r.routeKey(key(button,KeyEvent.KEY_PRESSED,0,KeyEvent.VK_ENTER)),"button Enter intercepted");
                same(op(r,"1","0","closeBox","0"),"1");
                check(r.routeKey(key(edit,KeyEvent.KEY_PRESSED,0,KeyEvent.VK_ESCAPE)),"blocked escape intercepted");
                check(SwingRenderer.virtualKey(KeyEvent.VK_F24)==135,"F24 Win32 mapping");
            });
            same(r.pollEvent("0"),event("1","KEY","88","C","10"));
            same(r.pollEvent("0"),event("1","KEY","112","","10"));
            same(r.pollEvent("0"),event("1","WM","0","HELP","10"+FS+"0"+FS+"0"));
            same(r.pollEvent("0"),event("1","KEY","13","","11"));
            same(r.pollEvent("0"),event("1","CMD","11","0",""));
            same(r.pollEvent("0"),event("1","KEY","27","","10"));
            same(r.pollEvent("0"),"");
            SwingUtilities.invokeAndWait(()->{
                JComponent panel=r.componentForTest("1","0"),edit=r.componentForTest("1","10"),button=r.componentForTest("1","11");
                int x=panel.getX()+edit.getX()+2,y=panel.getY()+edit.getY()+3;
                same(act(r,"windowAt",""+x,""+y),"1 10");
                same(act(r,"windowAt","-1","-1"),"");
                same(op(r,"1","10","mouseSub","LBUTTONDOWN"),"1");same(op(r,"1","0","mouseSub","LBUTTONDOWN"),"1");
                same(op(r,"1","10","mouseSub","LBUTTONUP"),"1");same(op(r,"1","10","mouseSub","MOUSEWHEEL"),"1");
                same(op(r,"1","10","mouseSub","NCMOUSELEAVE"),"0");
                r.routeMouse(mouse(edit,MouseEvent.MOUSE_PRESSED,InputEvent.BUTTON1_DOWN_MASK|InputEvent.SHIFT_DOWN_MASK,1,1,2,3,x,y));
                same(op(r,"1","10","mouse","state"),x+" "+y+" 1");
                same(op(r,"1","10","mouse","capture"),"");
                same(op(r,"1","11","mouse","getCapture"),"1 10");
                r.routeMouse(mouse(button,MouseEvent.MOUSE_RELEASED,0,1,1,2,3,x+20,y+10));
                same(op(r,"1","11","mouse","release"),"1 10");
                same(op(r,"1","11","mouse","getCapture"),"");
                r.routeMouse(new MouseWheelEvent(edit,MouseEvent.MOUSE_WHEEL,123,0,2,3,x,y,0,false,MouseWheelEvent.WHEEL_UNIT_SCROLL,3,-1));
                same(op(r,"1","10","mouse","cursor","crosshair"),"");
                same(op(r,"1","10","mouse","cursor","default"),"crosshair");
                // Trackbar setters do not generate user notifications.
                same(act(r,"msg","1","12","1029","1","30"),"0");
                same(act(r,"msg","1","12","1024","0","0"),"30");
                JSlider slider=(JSlider)r.componentForTest("1","12");
                slider.setValueIsAdjusting(true);slider.setValue(40);slider.setValueIsAdjusting(false);
            });
            String[] mouseDown=r.pollEvent("0").split(FS,-1);same(mouseDown[1],"MOUSE");same(mouseDown[2],"10");same(mouseDown[3],"LBUTTONDOWN");same(mouseDown[4],"lButton,Shift 2 3 0");
            String[] dialogDown=r.pollEvent("0").split(FS,-1);same(dialogDown[2],"0");
            same(r.pollEvent("0"),event("1","MOUSE","10","LBUTTONUP","None 22 13 0"));
            String[] wheel=r.pollEvent("0").split(FS,-1);same(wheel[3],"MOUSEWHEEL");check(wheel[4].endsWith(" 120"),"wheel delta");
            same(r.pollEvent("0"),event("1","NOTIFY","12","TRACK","30"+FS+"DRAG"));
            same(r.pollEvent("0"),event("1","NOTIFY","12","TRACK","40"+FS+"DRAG"));
            same(r.pollEvent("0"),event("1","NOTIFY","12","TRACK","40"+FS+"ENDTRACK"));
            same(r.pollEvent("0"),"");
            SwingUtilities.invokeAndWait(()->{
                sub(r,"0","RESIZE");sub(r,"0","POSCHANGED");sub(r,"0","SIZEMOVEENDED");
                same(op(r,"1","0","ra.init",geometrySpec()),"1");
                same(op(r,"1","0","size",""+(size[0]+100),""+(size[1]+50)),"1");
                Rectangle a=new Rectangle(before[0]);a.width+=100;a.height+=50;
                same(r.componentForTest("1","10").getBounds().toString(),a.toString());
                Rectangle b=new Rectangle(before[1]);b.translate(100,50);
                same(r.componentForTest("1","11").getBounds().toString(),b.toString());
                Rectangle old=before[2];
                Rectangle c=r.componentForTest("1","12").getBounds();
                same(""+c.x,""+(int)(old.x*(size[0]+100.0)/size[0]));
                same(""+c.y,""+(int)(old.y*(size[1]+50.0)/size[1]));
                same(r.componentForTest("1","13").getBounds().toString(),before[3].toString());
                same(op(r,"1","0","size",""+(size[0]-10),""+(size[1]-10)),"1");
                same(r.componentForTest("1","10").getBounds().toString(),before[0].toString());
                same(op(r,"1","0","ra.limits","[100,60]","[200,120]"),"1");
                same(op(r,"1","0","size","500","500"),"1");
                same(r.componentForTest("1","0").getSize().toString(),new Dimension(200,120).toString());
            });
            same(r.pollEvent("0"),event("1","WM","0","RESIZE",(size[0]+100)+FS+(size[1]+50)));
            same(r.pollEvent("0"),event("1","WM","0","POSCHANGED",""));
            same(r.pollEvent("0"),event("1","WM","0","RESIZE",size[0]+FS+size[1]));
            same(r.pollEvent("0"),event("1","WM","0","POSCHANGED",""));
            same(r.pollEvent("0"),event("1","WM","0","RESIZE","200"+FS+"120"));
            same(r.pollEvent("0"),event("1","WM","0","POSCHANGED",""));
            same(r.pollEvent("1500"),event("1","WM","0","SIZEMOVEENDED",""));
            same(r.pollEvent("100"),event("1","WM","0","RASIZEENDED",""));
            same(r.pollEvent("0"),"");
            SwingUtilities.invokeAndWait(()->{
                // Additional real child/tab geometry witness, independent of the RA example.
                same(act(r,"addControl","1",ctlAt("TAB","20","","3","3","65","45")),"1");
                same(op(r,"1","20","tab.ins","0","Page"),"0");
                same(act(r,"create",rec("key","2","parent","1","px","0","py","0","cx","30","cy","20","title","Child","fontName","Dialog","fontSize","8")).split(" ").length+"","4");
                same(op(r,"1","20","ra.page","2"),"1");
                same(act(r,"show","2","NORMAL"),"1");
                String area=op(r,"1","20","tab.rect","","");
                int[] bounds=java.util.Arrays.stream(area.split(" ")).mapToInt(Integer::parseInt).toArray();
                JComponent child=r.componentForTest("2","0");
                same(child.getSize().toString(),new Dimension(bounds[2]-bounds[0],bounds[3]-bounds[1]).toString());
                same(op(r,"1","20","size","140","95"),"1");
                int[] changed=java.util.Arrays.stream(op(r,"1","20","tab.rect","","").split(" ")).mapToInt(Integer::parseInt).toArray();
                same(child.getSize().toString(),new Dimension(changed[2]-changed[0],changed[3]-changed[1]).toString());
                same(act(r,"destroy","2"),"1");
                // Mouse hover is delivered once after the dwell; destruction drops capture.
                JComponent panel=r.componentForTest("1","0");
                same(op(r,"1","0","mouseSub","MOUSEHOVER"),"1");
                r.routeMouse(mouse(panel,MouseEvent.MOUSE_ENTERED,0,0,0,1,1,panel.getX()+1,panel.getY()+1));
                same(op(r,"1","0","mouse","capture"),"");
            });
            same(r.pollEvent("1500"),event("1","MOUSE","0","MOUSEHOVER","None 1 1 0"));
            same(act(r,"destroy","1"),"1");same(act(r,"keyDown","112"),"0");
            same(""+SwingRenderer.virtualKey(KeyEvent.VK_DELETE),"46");
            same(""+SwingRenderer.virtualKey(KeyEvent.VK_INSERT),"45");
            same(""+SwingRenderer.virtualKey(KeyEvent.VK_SEMICOLON),"186");
        }
        System.out.println("PASS "+count+" input/resize assertions");
    }
}

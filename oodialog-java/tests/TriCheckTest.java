package org.alchemy.oodialog;

import javax.swing.*;
import java.awt.*;
import java.awt.image.BufferedImage;
import java.util.Arrays;
import java.util.Objects;
import static org.alchemy.oodialog.RendererTest.*;

public final class TriCheckTest {
    static int checks;
    static void same(Object got,Object want){checks++;if(!Objects.equals(got,want))throw new AssertionError("expected "+want+" got "+got);}
    static int[] iconPixels(AbstractButton b){
        BufferedImage img=new BufferedImage(b.getWidth(),b.getHeight(),BufferedImage.TYPE_INT_RGB);
        Graphics2D g=img.createGraphics();b.paint(g);g.dispose();return img.getRGB(0,0,img.getWidth(),img.getHeight(),null,0,img.getWidth());
    }
    static void state(SwingRenderer r,String id,int value){same(msg(r,id,0xF0,0,0),Integer.toString(value));}
    static String event(String id){return String.join("\u001f","1","CMD",id,"0","");}
    public static void main(String[] args)throws Exception{
        try(SwingRenderer r=new SwingRenderer(true)){
            act(r,"create",spec("1"),ctl("CHECK","10","Three","3STATE"),ctl("CHECK","11","Normal",""),
                ctl("CHECK","12","Left","3STATE LTEXT"),ctl("RADIO","13","Radio","LTEXT"));
            SwingUtilities.invokeAndWait(()->{
                var tri=(StandardControls.TriCheck)r.componentForTest("1","10");
                tri.setSize(160,34);tri.setEnabled(true);
                state(r,"10",0);same(tri.isSelected(),false);same(tri.getAccessibleContext().getAccessibleStateSet().contains(javax.accessibility.AccessibleState.INDETERMINATE),false);int[] off=iconPixels(tri);
                same(msg(r,"10",0xF1,1,0),"0");state(r,"10",1);same(tri.isSelected(),true);int[] on=iconPixels(tri);
                same(msg(r,"10",0xF1,2,0),"0");state(r,"10",2);same(tri.isSelected(),false);same(tri.getCheckState(),2);same(tri.getAccessibleContext().getAccessibleStateSet().contains(javax.accessibility.AccessibleState.INDETERMINATE),true);
                int[] mixed=iconPixels(tri);same(Arrays.equals(off,on),false);same(Arrays.equals(mixed,off),false);same(Arrays.equals(mixed,on),false);
                same(msg(r,"10",0xF2,0,0),"0"); // wire GETSTATE follows WASM checked bit, not mixed.
                tri.setEnabled(false);int[] disabledMixed=iconPixels(tri);
                same(msg(r,"10",0xF1,0,0),"0");same(Arrays.equals(disabledMixed,iconPixels(tri)),false);
                same(msg(r,"10",0xF5,0,0),"0");state(r,"10",0);
                tri.setEnabled(true);
                // Physical Swing action pathway used by mouse/keyboard.
                tri.doClick(0);state(r,"10",1);same(tri.isSelected(),true);
                tri.doClick(0);state(r,"10",2);same(tri.isSelected(),false);
                tri.doClick(0);state(r,"10",0);same(tri.getIcon(),null);same(tri.getAccessibleContext().getAccessibleStateSet().contains(javax.accessibility.AccessibleState.INDETERMINATE),false);
                same(msg(r,"10",0xF5,0,0),"0");state(r,"10",1);
                same(msg(r,"10",0xF1,2,0),"0");same(msg(r,"10",0xF5,0,0),"0");state(r,"10",0);
                // Normal 2-state checkbox does not become checked for BM_SETCHECK(2).
                var normal=(JCheckBox)r.componentForTest("1","11");
                same(msg(r,"11",0xF1,2,0),"0");state(r,"11",0);same(normal.isSelected(),false);
                normal.doClick(0);state(r,"11",1);normal.doClick(0);state(r,"11",0);
                same(((AbstractButton)r.componentForTest("1","12")).getHorizontalTextPosition(),SwingConstants.LEFT);
                same(((AbstractButton)r.componentForTest("1","13")).getHorizontalTextPosition(),SwingConstants.LEFT);
            });
            for(int i=0;i<5;i++)same(r.pollEvent("0"),event("10"));
            for(int i=0;i<2;i++)same(r.pollEvent("0"),event("11"));
            same(r.pollEvent("0"),"");
        }
        System.out.println("PASS "+checks+" three-state checkbox assertions");
    }
}

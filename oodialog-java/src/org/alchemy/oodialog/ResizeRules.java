/*
 * ooDialog Java resizing. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (LICENSE).
 */
package org.alchemy.oodialog;

import javax.swing.JComponent;
import java.awt.Dimension;
import java.awt.Rectangle;
import java.util.*;

/** ResizingAdmin's ordered edge-pinning algorithm and restricted JSON wire grammar. */
final class ResizeRules {
    record Edge(String type,String anchor,String id){}
    record Box(int l,int t,int r,int b){
        static Box of(JComponent c){Rectangle r=c.getBounds();return new Box(r.x,r.y,r.x+r.width,r.y+r.height);}
        int coord(int side){return switch(side){case 0->l;case 1->t;case 2->r;default->b;};}
        double anchor(String edge){return switch(edge){case "LEFT"->l;case "TOP"->t;case "RIGHT"->r;case "BOTTOM"->b;case "XCENTER"->(l+r)/2.0;case "YCENTER"->(t+b)/2.0;default->throw new IllegalArgumentException("unknown edge "+edge);};}
        int span(int side){return side%2==0?r-l:b-t;}
    }
    static final class Item{
        final JComponent control;final Edge[] edges;final Box orig;Box cur;
        Item(JComponent c,Edge[] e){control=c;edges=e;orig=cur=Box.of(c);}
    }
    final Map<String,Item> items=new LinkedHashMap<>();
    final Box origin;final boolean ended;
    Dimension min,max;
    ResizeRules(JComponent panel,Map<String,JComponent> controls,String json){
        origin=new Box(0,0,panel.getWidth(),panel.getHeight());
        Map<?,?> spec=(Map<?,?>)Json.read(json);
        Edge[] defaults=edges((List<?>)spec.get("def"),0);
        for(Object row:(List<?>)spec.get("ctrls")){
            List<?> r=(List<?>)row;String id=r.get(0).toString();
            if(controls.containsKey(id))items.putIfAbsent(id,new Item(controls.get(id),edges(r,1)));
        }
        controls.forEach((key,c)->items.putIfAbsent(key,new Item(c,defaults)));
        ended=Objects.equals(spec.get("ended"),1);
        limits(spec.get("min"),spec.get("max"));
    }
    static Edge[] edges(List<?> a,int offset){
        if(a.size()!=offset+4)throw new IllegalArgumentException("four resize edges required");
        Edge[] e=new Edge[4];
        for(int i=0;i<4;i++){
            List<?> q=(List<?>)a.get(i+offset);
            if(q.size()!=3)throw new IllegalArgumentException("resize edge fields");
            String type=(String)q.get(0),anchor=(String)q.get(1);
            if(!Set.of("S","P","ML","MT").contains(type))throw new IllegalArgumentException("resize pin "+type);
            e[i]=new Edge(type,anchor,q.get(2).toString());
        }
        return e;
    }
    Dimension limit(Object a,Dimension fallback){
        if(a==null)return fallback;
        if(a.equals("initial"))return new Dimension(origin.r,origin.b);
        List<?> l=(List<?>)a;
        return new Dimension(Math.max(0,(Integer)l.get(0)),Math.max(0,(Integer)l.get(1)));
    }
    void limits(Object a,Object b){min=limit(a,new Dimension(60,30));max=limit(b,new Dimension(Integer.MAX_VALUE,Integer.MAX_VALUE));}
    Dimension clamp(int w,int h){return new Dimension(Math.max(min.width,Math.min(max.width,w)),Math.max(min.height,Math.min(max.height,h)));}
    void layout(JComponent panel){
        Box now=new Box(0,0,panel.getWidth(),panel.getHeight());
        for(Item it:items.values()){
            int[] q=new int[4];it.cur=new Box(0,0,0,0);
            for(int side=0;side<4;side++){
                Edge e=it.edges[side];Item pin=items.get(e.id);Box p=pin==null?origin:pin.orig, c=pin==null?now:pin.cur;
                q[side]=(int)switch(e.type){
                    case "S" -> it.orig.coord(side)-p.anchor(e.anchor)+c.anchor(e.anchor);
                    case "ML" -> q[0]+it.orig.span(0);
                    case "MT" -> q[1]+it.orig.span(1);
                    default -> c.coord(side)+(it.orig.coord(side)-p.coord(side))*((double)c.span(side)/(p.span(side)==0?1:p.span(side)));
                };
                it.cur=new Box(q[0],q[1],q[2],q[3]);
            }
            if(it.control.getParent()==panel)it.control.setBounds(q[0],q[1],Math.max(0,q[2]-q[0]),Math.max(0,q[3]-q[1]));
        }
        panel.revalidate();panel.repaint();
    }
    /** Only strings, integers, null, lists and objects occur in raSpec/raSizeJson.
        Strictly reject all other inputs instead of evaluating JSON as code. */
    static final class Json{
        final String s;int i;
        Json(String s){this.s=s;}
        static Object read(String s){Json j=new Json(s);Object v=j.value(0);j.space();if(j.i!=s.length())throw j.bad();return v;}
        IllegalArgumentException bad(){return new IllegalArgumentException("invalid resize JSON at "+i);}
        void space(){while(i<s.length()&&Character.isWhitespace(s.charAt(i)))i++;}
        boolean take(char c){space();if(i<s.length()&&s.charAt(i)==c){i++;return true;}return false;}
        void need(char c){if(!take(c))throw bad();}
        Object value(int depth){
            if(depth>16)throw bad();space();if(i>=s.length())throw bad();
            if(take('{')){Map<String,Object> m=new LinkedHashMap<>();if(take('}'))return m;do{String key=string();need(':');m.put(key,value(depth+1));}while(take(','));need('}');return m;}
            if(take('[')){List<Object> l=new ArrayList<>();if(take(']'))return l;do{l.add(value(depth+1));}while(take(','));need(']');return l;}
            if(s.charAt(i)=='"')return string();
            if(s.startsWith("null",i)){i+=4;return null;}
            int start=i;if(s.charAt(i)=='-')i++;while(i<s.length()&&s.charAt(i)>='0'&&s.charAt(i)<='9')i++;
            if(i==start)throw bad();return Integer.valueOf(s.substring(start,i));
        }
        String string(){
            need('"');StringBuilder out=new StringBuilder();
            while(i<s.length()){
                char c=s.charAt(i++);if(c=='"')return out.toString();if(c<32)throw bad();
                if(c!='\\'){out.append(c);continue;}
                if(i==s.length())throw bad();
                switch(s.charAt(i++)){
                    case '"':out.append('"');break;case '\\':out.append('\\');break;case '/':out.append('/');break;
                    case 'b':out.append('\b');break;case 'f':out.append('\f');break;case 'n':out.append('\n');break;case 'r':out.append('\r');break;case 't':out.append('\t');break;
                    case 'u':if(i+4>s.length())throw bad();try{out.append((char)Integer.parseInt(s.substring(i,i+4),16));}catch(NumberFormatException e){throw bad();}i+=4;break;
                    default:throw bad();
                }
            }
            throw bad();
        }
    }
}

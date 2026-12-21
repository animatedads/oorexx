/*
 * ooDialog Java raster image lists. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (LICENSE).
 */
package org.alchemy.oodialog;

import javax.swing.*;
import java.awt.*;
import java.awt.image.BufferedImage;
import java.util.*;
import java.util.List;
import java.util.function.Function;

/** Existing Wasm image-list wire format: [resource,x,y,w,h,optional RGB mask]. */
final class RasterIcons {
    private final Function<String,BufferedImage> images;
    private final Map<String,List<Icon>> lists=new HashMap<>();
    RasterIcons(Function<String,BufferedImage> images){this.images=images;}
    void set(String data,String type){
        String key=type.isEmpty()?"NORMAL":type;
        if(data.isEmpty()){lists.remove(key);return;}
        List<Icon> result=new ArrayList<>();
        for(Object row:(List<?>)ResizeRules.Json.read(data)){
            List<?> q=(List<?>)row;
            BufferedImage src=images.apply(q.get(0).toString());
            int x=(Integer)q.get(1),y=(Integer)q.get(2),w=(Integer)q.get(3),h=(Integer)q.get(4);
            if(src==null||x<0||y<0||w<=0||h<=0||x+(long)w>src.getWidth()||y+(long)h>src.getHeight()){result.add(null);continue;}
            BufferedImage out=new BufferedImage(w,h,BufferedImage.TYPE_INT_ARGB);
            int[] pixels=src.getRGB(x,y,w,h,null,0,w);
            if(q.size()>5&&!q.get(5).toString().isEmpty()){
                String[] rgb=q.get(5).toString().split(",");
                int mask=new Color(Integer.parseInt(rgb[0]),Integer.parseInt(rgb[1]),Integer.parseInt(rgb[2])).getRGB()&0xffffff;
                for(int i=0;i<pixels.length;i++)if((pixels[i]&0xffffff)==mask)pixels[i]&=0xffffff;
            }
            out.setRGB(0,0,w,h,pixels,0,w);result.add(new ImageIcon(out));
        }
        lists.put(key,result);
    }
    Icon get(int i,String type){
        List<Icon> list=lists.get(type);
        if(list==null&&!type.equals("STATE"))list=lists.getOrDefault("SMALL",lists.get("NORMAL"));
        return list==null||i<0||i>=list.size()?null:list.get(i);
    }
    Icon exact(int i,String type){List<Icon> l=lists.get(type);return l==null||i<0||i>=l.size()?null:l.get(i);}
    int height(String type){List<Icon> l=lists.get(type);if(l==null&&!type.equals("STATE"))l=lists.getOrDefault("SMALL",lists.get("NORMAL"));return l==null?0:l.stream().filter(Objects::nonNull).mapToInt(Icon::getIconHeight).max().orElse(0);}
    int width(String type){List<Icon> l=lists.get(type);if(l==null&&!type.equals("STATE"))l=lists.getOrDefault("SMALL",lists.get("NORMAL"));return l==null?0:l.stream().filter(Objects::nonNull).mapToInt(Icon::getIconWidth).max().orElse(0);}
    static Icon join(Icon a,Icon b){
        if(a==null)return b;if(b==null)return a;
        return new Icon(){
            public int getIconWidth(){return a.getIconWidth()+4+b.getIconWidth();}
            public int getIconHeight(){return Math.max(a.getIconHeight(),b.getIconHeight());}
            public void paintIcon(Component c,Graphics g,int x,int y){a.paintIcon(c,g,x,y+(getIconHeight()-a.getIconHeight())/2);b.paintIcon(c,g,x+a.getIconWidth()+4,y+(getIconHeight()-b.getIconHeight())/2);}
        };
    }
}

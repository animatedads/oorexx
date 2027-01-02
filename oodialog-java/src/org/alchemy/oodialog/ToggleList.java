package org.alchemy.oodialog;
import javax.swing.*;
import java.awt.event.*;

/** A list box with MULTI and without EXTSEL (Windows' LBS_MULTIPLESEL, dev34): a click or the space bar turns one item on or
    off and leaves the others; the arrows move the caret only.  As the page does from v0.45.0.
    Architecture: Tom Dyer.  Coding: Claude (Opus 5.6).  2 Jan 2027.  Copyright (c) 2027 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
final class ToggleList extends JList<String> {
    ToggleList(ListModel<String> model){
        super(model);setSelectionMode(ListSelectionModel.MULTIPLE_INTERVAL_SELECTION);
        InputMap keys=getInputMap(WHEN_FOCUSED);                                  // Swing's own actions for Ctrl with these keys
        String[][] to={{"UP","selectPreviousRowChangeLead"},{"DOWN","selectNextRowChangeLead"},{"LEFT","selectPreviousRowChangeLead"},{"RIGHT","selectNextRowChangeLead"},
            {"HOME","selectFirstRowChangeLead"},{"END","selectLastRowChangeLead"},{"PAGE_UP","scrollUpChangeLead"},{"PAGE_DOWN","scrollDownChangeLead"},{"SPACE","toggleAndAnchor"}};
        for(String[] k:to)keys.put(KeyStroke.getKeyStroke(k[0]),k[1]);
    }
    /* The list's own way selects the item alone.  It is let run, so that every listener sees the mouse, and then put right;
       until the button is let go the model says that it is still adjusting, so the program hears of one change. */
    @Override protected void processMouseEvent(MouseEvent e){
        if(e.getID()!=MouseEvent.MOUSE_PRESSED||e.getButton()!=MouseEvent.BUTTON1||!isEnabled()){super.processMouseEvent(e);return;}
        int[] before=getSelectedIndices();super.processMouseEvent(e);setSelectedIndices(before);
        int i=locationToIndex(e.getPoint());
        if(i>=0&&getCellBounds(i,i).contains(e.getPoint())){if(isSelectedIndex(i))removeSelectionInterval(i,i);else addSelectionInterval(i,i);}
    }
    @Override protected void processMouseMotionEvent(MouseEvent e){
        if(e.getID()!=MouseEvent.MOUSE_DRAGGED){super.processMouseMotionEvent(e);return;}
        int[] before=getSelectedIndices();int lead=getLeadSelectionIndex();super.processMouseMotionEvent(e);setSelectedIndices(before);
        ((DefaultListSelectionModel)getSelectionModel()).moveLeadSelectionIndex(lead);
    }
}
